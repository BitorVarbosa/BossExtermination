# DyingHero (DH): gameplay systems and content

Research note for the Boss Extermination (BE) Game Design Document. Scope: everything DH does at the rules level (loop,
timer, goals, map generation, characters, levelling, combat, monsters, bosses, map items, statuses, artifacts) plus the
few presentation details the BE brief asks for (hover springs, hit feedback).

Conventions
- Paths are relative to the DH root `C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero` unless prefixed `DD:` or `BE:`.
- Values come from code and serialized YAML. Prefab values were resolved through the variant chain
  `MapElement.prefab -> MapElementEntity.prefab -> Enemy.prefab -> Enemy_<Tier>.prefab -> <enemy>.prefab`. The
  override targets were checked by recomputing Unity's nested fileIDs (`(sourceId XOR prefabInstanceId) & 0x7FFF...`),
  so stale overrides are flagged instead of being reported as values.
- "Computed" means derived by me from the code and data (not stored anywhere in DH).
- Sibling notes cover DD: `BE: docs/research/dd_turns_movement.md`, `dd_combat.md`, `dd_enemy_ai.md`, `dd_items.md`,
  `dd_skills.md`, `dd_stats_progression.md`. This note only refers to them where DH concepts map to DD systems.

---

## 1. How it works in play (player-facing rules)

### 1.1 Session flow
1. **Main menu** (`Assets/Scenes/MainMenu.unity`, `Assets/Scripts/UI/MainMenu/MainMenuUI.cs`): title placeholder "Very
   Cool Game Name", buttons PLAY and QUIT. The menu and its buttons spring in from off-screen (0.15 s, then 0.1 s).
2. **Level selection = boss selection** (`Assets/Scenes/LevelSelection.unity`, `UI/LevelSelection/LevelSelectionUI.cs`,
   `LevelButtonUI.cs`): 10 buttons. 3 carry a `MapPresetData` ("Lair of the Dragon", "The Wall of Scales", "Return of
   the Lich"); the other 7 have no preset and show **"Locked"** with black backgrounds. Hovering a button shows the
   preset description. Clicking stores the preset in the static `GameController.SelectedMap`. There is no Random
   option and no difficulty.
3. **Character selection** (panel in the same scene, `UI/LevelSelection/CharacterSelectionUI.cs`): one button per
   prefab in `PlayerCharacterDatabase` (2 characters). The panel shows name, description, sprite, Health, Armor and
   Damage. It shows **no skill and no difficulty**. Start loads the `Game` scene. Back returns to the boss list.
4. **Game** (`Assets/Scenes/Game.unity`): the hero spawns at the **centre (0, 0)** of a 21 x 21 board. Pause panel:
   RESUME, SETTINGS, MAIN MENU, QUIT TO DESKTOP. End panels: "VICTORY" or "GAME OVER" with a reason line, and Restart
   (reloads `Game` with the same boss and character, `UI/EndGame/EndGamePanelsUI.cs`).
   No save, no meta-progression, no unlocks.

### 1.2 The board
- One occupant per cell: hero, monster, boss, item, obstacle (`Assets/Scripts/Map/MapData.cs`, a
  `Dictionary<Vector2Int, MapElement>`). Nothing stacks. Items block movement like walls.
- No fog of war, no line of sight. The whole map is generated and live from turn 0. The camera (Cinemachine,
  orthographic size 4) follows the hero and is confined to the map; it zooms in from 2x at game start through a spring
  (`Assets/Scripts/Camera/CameraController.cs`).
- Every element is drawn as a **card**: a framed background plus a sprite. Entities also print their current Life,
  Armor (hidden at 0), Damage ("Power", hidden at 0) and status icons on the card (`Map/MapElementEntityLabels.cs`).
  This is DH's only enemy "tooltip": numbers are always visible on the board.
- Cells are 1.05 x 1.3 world units (taller than wide, `ScriptableObjects/Resources/MapData.asset`
  `_worldPositionMultiplier`).

### 1.3 A turn
- Sides alternate: **PLAYER** then **ENEMY**. Each side goes through `START -> STANDBY -> ACTION -> END`
  (`Assets/Scripts/TurnData.cs`). `GameController` auto-advances every non-ACTION phase after 0.02 s. ACTION ends only
  when the actor calls `TurnData.NextPhase()` (the hero after its move/bump tween; `EnemyController` after all enemy
  actions).
- What costs the hero's turn: **a successful step**, or **a bump into anything** (monster, boss, item, chest, tree,
  rock). A bump never moves the hero.
- What does not cost a turn: moving into the map edge (nothing happens), using the skill (HUD button, usable at any
  time, even during the enemy phase), and the artifact popups.
- The game does not lock keyboard movement while popups are open (`Player/PlayerInput.cs` only blocks mouse clicks over
  UI).

### 1.4 Movement and input
- **4 directions only.** Keyboard WASD or arrows, gamepad stick or D-pad (`Assets/Settings/InputSystem_Actions.inputactions`,
  action `Move`). A diagonal input is reduced to one axis and **x wins over y** (`Player/PlayerInput.cs` `MoveInput`,
  lines 97-116).
- Mouse: 4 clickable arrow buttons sit on the hero's 4 neighbours (`Player/PlayerInputButton.cs`; directions (0,1),
  (1,0), (0,-1), (-1,0) in `Game.unity`). Each is tinted by what the neighbour holds: empty, attackable (has health) or
  interactable (anything else) (`Player/PlayerButtonVisual.cs`). Buttons outside the map are hidden.
- No click-to-travel, no cell targeting, no diagonal moves.

### 1.5 The bump: DH's core rule (mutual exchange)
When the hero moves into an occupied cell (`Player/PlayerController.cs` `MovePlayer` lines 43-59, `ResolveInteraction`
lines 66-89), in this order:
1. If the target has health, the hero hits it (hero Damage minus target Armor, see 1.6).
2. If that killed it, the hero **loots** it: all its wallet gold, plus its drops (XP, gold, artifacts)
   (`LootElement`, lines 91-100).
3. If the target has a Damage stat, **the target hits the hero back, even if it just died** (the dead object is only
   destroyed a frame later). Every melee contact is a trade of blows.
4. Every `MapAction` on the target runs (potion, armor upgrade, chest).

Monsters that attack on their own (only the Ogre in shipped content) use the same exchange in reverse: the monster
hits, then **the hero hits it back** (`Enemy/AttackTypeAroundEnemyAction.cs` `HandleInteraction`). Initiative changes
only who strikes first; both always strike.

Consequence: HP is the currency of progress. A level-1 "Cool Guy" (30 HP, 1 Armor, 5 Damage) pays 9 HP to kill one
Skeleton (5 HP, 10 Damage) in a single bump. This is why the game is called DyingHero.

### 1.6 Damage, armor and statuses
- Damage is an integer: `max(|damage| - Armor, 0)`, unless the hit is **Piercing** (ignores armor)
  (`Map/MapElementHealth.cs` `TakeDamage`, lines 64-83). A hit reduced to 0 is "resisted" (block feedback).
- No crits, dodge, elements, resistances or level gap.
- Statuses are damage-over-time with stacks = **remaining ticks**, not intensity. Burn: 2 flat per tick. Poison: 20 %
  of max HP per tick. A tick happens at the END phase of the victim's side and consumes 1 stack. Status damage is not
  piercing, so armor reduces it (`Status/DamageStatus.cs`). Only artifacts apply statuses, and only to monsters.

### 1.7 Levelling
- **XP sources: kills only.** Every monster, including bosses, gives **1 XP** (`MapElementDrops._expDrop` = 1 on
  `Prefabs/MapElements/MapElementEntity.prefab`, never overridden). Only a kill by the hero's own bump loots; kills by
  counter-hits during an enemy attack, statuses or area damage give no XP and no gold.
- **10 XP per level, always** (flat XP curve). Overflow XP is kept.
- Each level multiplies base Max Health, Armor and Damage together by an S-shaped curve that reaches **x5 at level
  10** and stays there (levels themselves are uncapped). Current HP keeps its percentage when Max Health grows, so a
  level-up partially heals.
- No attribute points, no choices on level-up.

### 1.8 The skill (one per character)
- One HUD button ("SKILL!") with a cooldown number (`UI/HUD/PlayerSkillUI.cs`). No keyboard binding.
- Both characters have **Healing: +20 HP, then a 5-turn cooldown** (`Player/PlayerSkill.cs`,
  `Player/PlayerSkills/HealingPlayerSkill.cs`). It is a **free action**. Used at full HP it heals nothing but still
  goes on cooldown. The description text is a placeholder ("Insert really cool description here...").

### 1.9 Things on the map
- **Health Potion**: bump it for +10 HP; it is consumed even at full HP.
- **Armor Upgrade**: bump it for +1 Armor, permanent (not scaled by level).
- **Treasure Chest**: bump it to open "CHOOSE AN ARTIFACT": pick 1 of 3 random artifacts you do not own, or Discard.
  With 8 artifacts equipped, the pick opens a Replace popup (choose which to drop, or discard the new one).
- **Tree / Rock**: inert walls; bumping one wastes the turn (unless the Titan Gloves artifact destroys it).
- Gold (from Goblins, Wolves, Zombies) is collected but **never shown or spent**.

### 1.10 Monsters and bosses
- Three tiers placed by distance from the centre: Weak everywhere except on the two axes through the spawn, Average
  anywhere, Strong (and the boss) only in the four corner zones at least 3 cells out on both axes (2.3). Items sit in
  the inner 15 x 15 square.
- **Almost no monster ever attacks first.** Weak, Average (except the Ogre) and Strong monsters only wander, very
  rarely (every 8-61 enemy turns depending on the tier), and hurt the hero only by **hitting back when bumped**. In BE
  terms they are all "passive creatures that fight back".
- The **Ogre** is the only hunter: it waits until the hero is within 2 cells (a 5 x 5 square), steps toward the hero
  every 2-3 enemy turns, and attacks every enemy turn when orthogonally adjacent (30 damage).
- **Bosses never move or attack first.** They are stat walls with a kill goal. The Lich additionally spawns 20
  Skeletons at random empty cells anywhere on the map every 26 enemy turns.
- Because of a bug (2.17), wandering monsters always try to step **left** first, so the population drifts toward the
  left edge over time.

### 1.11 Goals, the "Doomsday" timer, win and loss
- The goal list (HUD "Goals:" text) holds one `GoalTracker` per `Goal` component on the map. Shipped content has
  exactly one: the boss's `KillGoal` ("Kill the Dragon", "Kill the Lich", "Kill Armored Lizard", 0/1).
- The timer is shown as a vertical timeline labelled **"Doomsday 300"** with one section per round (6 sections) and a
  pointer that moves down by `TurnNumber / MaxTurns`, plus a "Turn: N" label (`UI/HUD/TurnTimerUI.cs`). There are
  **no warnings**, no colour changes, no events at thresholds.
- At the END of every hero turn (`GameController.cs` `PhaseChangeRoutine`, lines 66-84): if every goal is complete,
  **victory**; else if `TurnNumber >= MaxTurns` (300), **defeat** with "Too late! The world is already lost". The hero
  dying at any moment is an immediate **defeat** with "You Died" (`UI/EndGame/GameOverPanelUI.cs`).
- Turns are numbered from 0, so the hero gets turns 0..300 (301 actions); the time-out fires at the end of turn 300.
  A boss killed by a status tick during the enemy phase counts at the next hero END phase.

### 1.12 HUD and feedback
- HUD: Life bar (current/max), XP bar (current/needed), Level, Armor, Damage, coordinates X/Y, Goals, Doomsday
  timeline, Skill button, 8 artifact slots (tooltip = name + description), Map button, Options button. HUD tooltips
  have headers only ("Life", "Armor", "Damage", "Level", "Experience", "Map", "Options") with empty bodies.
- **Map panel** (`UI/Map/MapPanelUI.cs`): a minimap that shows only elements with a `MapElementIcon`: the hero and the
  boss. The boss location is therefore **known from turn 0**. All bosses inherit the icon name "Dragon" (placeholder).
- **Hover**: pointing at any element except the hero makes its card wobble: the frame gets a rotation kick toward the
  cursor side and the sprite squashes, both on springs (`Map/MapElementSprings.cs`, numbers in 2.16).
- Hits: number pops (damage, heal, XP, "level up"), screen impulse, freeze frame 0.02 s, flicker, shakes, blood decals
  and particles (Feel MMF players on `MapElementEntity.prefab`, numbers in 2.16).

---

## 2. Data & numbers

### 2.1 Core constants

| Constant | Value | Where |
|---|---|---|
| `TurnData.ROUND_TURNS` | 50 | `Assets/Scripts/TurnData.cs:9` |
| `TurnData.MaxTurns` | `Rounds * ROUND_TURNS` | `TurnData.cs:17` |
| Phase order | START, STANDBY, ACTION, END (enum 0-3); owners PLAYER (0), ENEMY (1) | `TurnData.cs:78-90` |
| Auto-phase wait | 0.02 s per non-ACTION phase | `GameController.cs:82` |
| `MapElement.MOVE_DURATION` | 0.2 s (OutQuint) | `Map/MapElement.cs:11` |
| Bump animation | 0.1 s to 75 % of the way (hit resolves at the apex), 0.2 s back | `MapElement.cs:93-121` |
| `MapElementLevel.MAX_LEVEL` | 10 (only normalises the curves; not a cap) | `Map/MapElementLevel.cs:7` |
| `MapElementLevel.BASE_EXP` | 10 | `MapElementLevel.cs:8` |
| Level modifier order | 0 (`LEVEL_STAT_BONUS_ORDER`) | `MapElementLevel.cs:9` |
| Artifact modifier orders | Flat 1, PercentAdd 2, PercentMult 3 | `Artifacts/Artifact.cs:6-8` |
| `StatModType` | Flat = 100, PercentAdd = 200, PercentMult = 300 (default order = the type value) | `CharacterStats/StatModifier.cs` |
| Stat rounding | `RoundDigits 0` on every entity stat, `Math.Round` = banker's rounding (12.5 -> 12, 7.5 -> 8) | `MapElementEntity.prefab`, `CharacterStat.cs:123` |
| Cell pitch | 1.05 x 1.3 world units | `ScriptableObjects/Resources/MapData.asset` |
| Camera | ortho size 4; confiner = (abs(xmin) + abs(xmax) + 5) x 1.05 by (abs(ymin) + abs(ymax) + 1) x 1.3 = 26.25 x 27.3 units | `Game.unity`, `Camera/CameraController.cs:44-45` |
| Player artifact cap | `_maxArtifacts` 8 (entity default 99) | `Prefabs/Resources/Player/*.prefab` |
| Chest offer | 3 artifacts, no repeats, excluding owned | `Map/Actions/ChestOpenAction.cs:13` |
| Proximity toggle | `PlayerDistanceSetActive.CLOSE_DISTANCE` 2 units (component unused) | `Player/PlayerDistanceSetActive.cs` |

### 2.2 Map presets (`Assets/ScriptableObjects/MapPresets/*.asset`, class `Assets/Scripts/Map/MapPresetData.cs`)

`MapPresetData` = `PresetName`, `PresetDescription`, `Rounds`, `Generator`.

| Asset | PresetName | PresetDescription (verbatim) | Rounds | MaxTurns | Generator | Boss |
|---|---|---|---|---|---|---|
| `DragonPreset` | Lair of the Dragon | [Placeholder] Default boss with no quirks | 6 | 300 | `DragonGenerator` | Dragon_Boss (required) |
| `ArmoredLizardPreset` | The Wall of Scales | [Placeholder] The thick Armored Lizard has a gigantic armor to bypass. | 6 | 300 | `ArmoredLizardGenerator` | Armored_Boss (required) |
| `LichPreset` | Return of the Lich | [Placeholder] Every few turns, the LIch's army grows, spawning more enemies. | 6 | 300 | `LichGenerator` | Lich_Boss (required) |
| `PlaceholderPreset` | Name | Description | 6 | 300 | `ClassicGenerator` | random from `EnemyBossDatabase` = Dragon only |

- `Game.unity` `GameController._defaultMap` = `DragonPreset` (used when the Game scene is played directly).
- `LevelSelection.unity`: `LevelButton` = Dragon, `LevelButton (1)` = Armored Lizard, `LevelButton (2)` = Lich,
  `LevelButton (3)`..`(9)` = none (Locked). `PlaceholderPreset` is only the prefab default of `LevelButton.prefab`.

### 2.3 Map generation (`Assets/Scripts/Map/Generators/MapGeneratorClassic.cs`, assets in `ScriptableObjects/MapGenerators/`)

All four generator assets are **identical except `_requiredBosses`**:

| Field | Value (all 4 generators) |
|---|---|
| `_mapLimitsX`, `_mapLimitsY` | (-10, 10), (-10, 10) -> 21 x 21 = 441 cells, inclusive |
| `_bossMinimumDistance` | (3, 3) |
| `_requiredBosses` | Dragon_Boss / Armored_Boss / Lich_Boss / none (Classic) |
| `_bosses` | `EnemyBossDatabase` (contains only Dragon_Boss) |
| `_maxBosses` | 1 |
| `_obstaclesPerRow` | (1, 6) -> `Random.Range(1, 6)` = 1..5 per row (int upper bound exclusive) |
| `_obstaclesMinimumDistance` | (1, 1) |
| `_obstacles` | `ObstaclesDatabase` (Rock_Obstacle, Tree_Obstacle) |
| `_itemDatabase` | `ItemsDatabase` (ArmorUpgrade_Item, HealthPotion_Item, TreasureChest_Item) |
| `_itemMinimumDistance` / `_itemMaximumDistance` | (0, 0) / (7, 7) |
| `_itemAmount` | 30 |
| `_enemiesStrong`, `_strongMinimumDistance`, `_maxStrong` | `EnemyStrongDatabase`, (3, 3), 30 |
| `_enemiesWeak`, `_weakMaximumDistance`, `_maxWeak` | `EnemyWeakDatabase`, (10, 10), 140 |
| `_enemiesAverage`, `_maxAverage` | `EnemyAverageDatabase`, 40 |
| `_uniqueElementDatabase` | none; the field is **never read** by the code |

**Spawn order and rules** (`GenerateMap`, lines 42-73). The hero is already at (0, 0) (`GameController.Start` spawns
the player before generating). Each group only uses cells empty at that moment; each chosen cell is removed from the
list; the element type is drawn **uniformly with replacement** from the database (`MapGenerator.SpawnAmountRandomly`).

"Distance" is **per axis with AND**: `|x| >= min.x AND |y| >= min.y AND |x| <= max.x AND |y| <= max.y`
(`MapGenerator.GetPositionsBetweenRange`, lines 76-96). A minimum therefore excludes a **cross** along both axes, not a
square around the centre.

| # | Group | Allowed cells | Candidate cells | Count |
|---|---|---|---|---|
| 1 | Boss | `abs(x) >= 3 AND abs(y) >= 3` (four 8 x 8 corner blocks) | 256 | 1 (required one, else random) |
| 2 | Obstacles | rows y = -9..8 except 0 (17 rows); per row x = -10..9 except 0 (19 cells) | 323 | 1..5 per row: 17..85, mean 51 (computed) |
| 3 | Items | `abs(x) <= 7 AND abs(y) <= 7` (15 x 15 around the centre) | 225 | 30 (about 10 of each type, computed) |
| 4 | Strong | `abs(x) >= 3 AND abs(y) >= 3` | 256 | 30 |
| 5 | Weak | `abs(x) >= 1 AND abs(y) >= 1` (everything off the two axes) | 400 | 140 |
| 6 | Average | anywhere | 441 | 40 |

Computed consequences:
- Occupancy: about 1 + 51 + 30 + 30 + 140 + 40 = 292 elements plus the hero = **293 of 441 cells (66 %)**, about 148
  empty. Every group fits; none runs out of cells.
- Enemies: 210 + 1 boss. Expected per type: Weak 28 each of 5, Average about 13 each of 3, Strong 15 each of 2.
- The two axes (x = 0 or y = 0, 41 cells) hold only the hero, items and Average monsters: no obstacles, no Weak, no
  Strong, no boss. They work as **safe roads** out of the centre. The cross `|x| <= 2 OR |y| <= 2` (185 cells) never
  holds Strong monsters or the boss.
- Rows y = -10, 9, 10 and column x = 10 never get obstacles (loop bounds `MapLimitsY.x + 1 .. MapLimitsY.y - 2` and
  `GetRowPositions` stops before `_mapLimitsX.y`).
- Boss distance from the start: Manhattan 6..20, mean 13 (|x| and |y| uniform on 3..10).
- XP on the map at start: 211 (21 levels' worth). Gold: about 84 gold carriers x 5 = about 420.
- Per-boss map rules: **none in the generator**. The only boss-specific behaviour (Lich spawning) lives on the boss
  prefab, not in the generator.

### 2.4 Player characters (`Assets/Prefabs/Resources/Player/`, database `ScriptableObjects/MapElementDatabases/PlayerCharacterDatabase.asset`)

Both are variants of `MapElementEntity.prefab`. They replace the base `MapElementInventory` with
`PlayerMapElementInventory` and add `MapElementIcon` ("Player") and a `HealingPlayerSkill`.

| Prefab | `_mapElementName` | Description | Max Health | Armor | Damage | Skill (`_skillName`, `_interval`) | Artifacts | Stats curve end |
|---|---|---|---|---|---|---|---|---|
| `Player_Entity` | Cool Guy | "A very cool guy with no special talents." | 30 | 1 | 5 | Healing, 5 | 8 | 5 |
| `SecondPlayer_Entity` | Another Guy | "Some other guy with no talents as well." | 40 | 1 | 3 | Other Healing, 5 | 8 | 5 |

- Both skills are the same class: `HealingPlayerSkill.ResolveSkill` = `Heal(new Heal(20))`, hard-coded 20
  (`Player/PlayerSkills/HealingPlayerSkill.cs:7`).
- Live `MapElement` overrides on both: `_turnOwnerType` 0 (PLAYER, so statuses on the hero would tick at the PLAYER
  END phase), the name and description above, and the `PlayerType` tag. Only the sprite and the stats differ between
  the two characters; there is no difficulty field.
- Stale overrides on both prefabs (target components or fields that no longer exist, ignored by Unity): `_damage = 10`,
  `_damage.BaseValue = 10`, `_maxHealth = 50`, `_maxHealth.BaseValue = 50`, `_armor.BaseValue = 2`, and
  `_turnOwnerType = 0` on `MapElementStatus`. The live values are the ones in the table.
- `Game.unity` `PlayerController._playerElementPrefab` = `Player_Entity` (fallback when no character was chosen).

### 2.5 Levels and XP (`Assets/Scripts/Map/MapElementLevel.cs`)

```
GetExpToLevel() = RoundToInt(BASE_EXP * expCurve(level / MAX_LEVEL))          // = 10 for every level
AddEXP(e):  exp += |e|;  if exp >= need: exp = keepResidual ? exp - need : 0;  LevelUp()   // at most 1 level per call
LevelUp():  level++;  m = statsCurve(level / 10) - 1
            MaxHealth, Armor, Damage each get PercentMult(m, order 0, source = level component)  // replaces the old one
```
- Serialized on `MapElementEntity.prefab`: `_keepResidualExperience 1`; `_expCurve` keys (0, 1) and (1, 1) (flat);
  `_statsCurve` keys (0, 1) and (1, 10), overridden on both players to end at **5**. Keys have zero tangents, so the
  curve is a smoothstep: `statsCurve(t) = 1 + (end - 1) * (3t^2 - 2t^3)`; post-infinity clamps.
- Level 1 has no modifier (x1.0). The level-1 point of the curve (x1.112) is never applied.
- Max HP change keeps the percentage, only upward: `new = round(pct * newMax)` if higher
  (`MapElementHealth.HandleMaxHealthChanged`, lines 116-123).

Computed growth (players, banker's rounding at 0 digits). Kills needed to reach level L = 10 x (L - 1).

| Level | Multiplier | Cool Guy HP / Armor / Damage | Another Guy HP / Armor / Damage |
|---|---|---|---|
| 1 | 1.000 | 30 / 1 / 5 | 40 / 1 / 3 |
| 2 | 1.416 | 42 / 1 / 7 | 57 / 1 / 4 |
| 3 | 1.864 | 56 / 2 / 9 | 75 / 2 / 6 |
| 4 | 2.408 | 72 / 2 / 12 | 96 / 2 / 7 |
| 5 | 3.000 | 90 / 3 / 15 | 120 / 3 / 9 |
| 6 | 3.592 | 108 / 4 / 18 | 144 / 4 / 11 |
| 7 | 4.136 | 124 / 4 / 21 | 165 / 4 / 12 |
| 8 | 4.584 | 138 / 5 / 23 | 183 / 5 / 14 |
| 9 | 4.888 | 147 / 5 / 24 | 196 / 5 / 15 |
| 10+ | 5.000 | 150 / 5 / 25 | 200 / 5 / 15 |

Monsters also carry `MapElementLevel` (entity base) but never gain XP, so they stay at base stats.

### 2.6 Monster roster

Live values after resolving the variant chain. Every monster: `MapElementDrops` XP 1, drop gold 0, no artifact drops;
`MapElementWallet` gold as listed (looted on kill); type tag `EnemyType`; `_mapElementName` empty (no display names).

| Tier | Prefab (`Assets/Prefabs/Resources/...`) | HP | Armor | Damage | Gold | Behaviour (components) |
|---|---|---|---|---|---|---|
| Weak | `EnemyWeak/Goblin_Enemy` | 10 | 0 | 5 | 5 | Wander (tier base) |
| Weak | `EnemyWeak/Skeleton_Enemy` | 5 | 0 | 10 | 0 | Wander |
| Weak | `EnemyWeak/Spider_Enemy` | 20 | 0 | 3 | 0 | Wander |
| Weak | `EnemyWeak/Wolf_Enemy` | 15 | 0 | 7 | 5 | Wander |
| Weak | `EnemyWeak/Zombie_Enemy` | 30 | 0 | 2 | 5 | Wander |
| Average | `EnemyAverage/Bear_Enemy` | 40 | 0 | 20 | 0 | Wander |
| Average | `EnemyAverage/Golem_Enemy` | 30 | **5** | 20 | 0 | Wander |
| Average | `EnemyAverage/Ogre_Enemy` | 30 | 0 | 30 | 0 | **Hunter**: wander removed; Attack + Chase (2.7) |
| Strong | `EnemyStrong/Demon_Enemy` | 60 | 0 | 40 | 0 | Wander |
| Strong | `EnemyStrong/EvilMage_Enemy` | 20 | 0 | 60 | 0 | Wander |
| Boss | `EnemyBoss/Dragon_Boss` | 600 | 35 | 20 | 0 | none (static); `KillGoal` "Kill the Dragon" |
| Boss | `EnemyBoss/Lich_Boss` | 400 | 40 | 30 | 0 | Spawn 20 Skeletons (2.8); `KillGoal` "Kill the Lich" |
| Boss | `EnemyBoss/Armored_Boss` | 200 | **150** | 30 | 0 | none (static); `KillGoal` "Kill Armored Lizard" |

- `Dragon_Boss` also has a stale `_maxHealth.BaseValue = 200` on a non-existent target; the live value is 600.
- Bosses share `Enemy_Boss.prefab`'s `MapElementIcon` "Dragon" (minimap icon and tooltip), not overridden.

Tier base behaviour (`Assets/Prefabs/MapElements/Enemy_<Tier>.prefab`, one `MoveEnemyAction`, order 0, time 0 s):

| Tier | `_turnInterval` | `_randomIntervalOffset` | Acts every (computed) |
|---|---|---|---|
| Weak | 10 | (-3, 3) | 8-14 enemy turns |
| Average | 25 | (-5, 10) | 21-36 enemy turns |
| Strong | 50 | (-10, 10) | 41-61 enemy turns |
| Boss | none | | never moves |

### 2.7 AI building blocks (`Assets/Scripts/Enemy/`, `Assets/Scripts/Conditions/`)

**`EnemyController`** (`Enemy/EnemyController.cs`): at ENEMY ACTION it collects the `EnemyAction` components of
**every** element tagged `EnemyType` on the whole map, sorts them by `_actionOrder`, runs all actions of one order in
the same frame, waits for the largest `_actionTime` among those that acted, then the next order. Then `NextPhase()`.

**`EnemyAction`** (`Enemy/EnemyAction.cs`) fields: `_turnInterval`, `_randomIntervalOffset` (x..y inclusive),
`_actionOrder`, `_actionTime`, `_holdUntilTrue`, `_conditions[]`.
```
ResetInterval(): current = max(0, turnInterval + Random.Range(offset.x, offset.y + 1))
Act(): if waiting < current: waiting++; return false          // so the period is current + 1 enemy turns
       if any condition false: waiting = holdUntilTrue ? 1 : 0; return false
       if ResolveAction(): ResetInterval(); waiting = 0; return true
       waiting = holdUntilTrue ? 1 : 0; return false
```
With `_holdUntilTrue` the action stays armed while its conditions are false. Without it, a failed condition restarts
the whole wait.

| Action | Parameters | Rule | Used by |
|---|---|---|---|
| `MoveEnemyAction` | none | Step 1 cell in 4 directions, first free one. Intended random; **always tries left, right, up, down in that order** (bug) | Weak/Average/Strong bases |
| `ChasePlayerEnemyAction` | `_debugPath` | A* path to the hero (4-dir, occupied cells block); step to `path[0]` unless it is the hero | Ogre |
| `AttackTypeAroundEnemyAction` | `_targets` FIRST/ALL, `_targetTypes[]`, `_range` (min 1) | Scan the square of radius `_range`; bump-attack the first (or each) target of those types; mutual damage; no line of sight | Ogre |
| `FleeFromPlayerEnemyAction` | `_debugPath` | Path toward the map corner opposite the hero (`returnFailedPath` true), step if free | **unused** |
| `RandomSpawnElementEnemyAction` | `_element`, `_VFX`, `_spawns` (999) | Spawn `_spawns` copies at random empty cells **anywhere on the map** | Lich |
| `AreaSpawnElementEnemyAction` | `_element`, `_range`, `_maxSpawns` (999), `_chance` 0-100 | For each empty cell in the square of radius `_range`: spawn if `Random.Range(0, 100) <= _chance` (so 0 still gives 1 %), up to `_maxSpawns` | **unused** |

| Condition | Parameters | Rule |
|---|---|---|
| `PlayerDistanceCondition` | `IS_WITHING_RANGE` / `NOT_WITHING_RANGE`, `_range` (min 1) | Hero inside the square of radius `_range` (Chebyshev, diagonals included), or not |
| `TypeAdjacentCondition` | `_targetTypes[]` | An element of one of the types is **orthogonally** adjacent |

**Ogre setup** (`Prefabs/Resources/EnemyAverage/Ogre_Enemy.prefab`): removes the tier `MoveEnemyAction`, adds
- `AttackTypeAroundEnemyAction`: interval 0, offset (0, 0), order 0, time 0.8 s, `_holdUntilTrue` 1, condition
  `TypeAdjacentCondition` [PlayerType] (label "PlayerIsAdjacent"), targets FIRST, types [PlayerType], range 1.
- `ChasePlayerEnemyAction`: interval 2, offset (-1, 0) (acts every 2-3 enemy turns), order 1, time 0, no hold,
  condition `PlayerDistanceCondition` IS_WITHING_RANGE, range 2 (label "PlayerWithingChaseRange").

**`PathFinder`** (`Map/PathFinder.cs`, 175 lines): A*-like over a static dictionary of every map tile, 4-neighbour,
`G` = Manhattan distance from the start (not the accumulated cost), any occupied cell blocks except the goal, open
list sorted with `OrderBy` each step. Paths are valid but not always shortest; cost grows quickly with map size.

### 2.8 Bosses in detail
| Boss | HP / Armor / Damage | Map rule | Behaviour | What beats it (DH logic) |
|---|---|---|---|---|
| Dragon ("Lair of the Dragon") | 600 / 35 / 20 | required boss, otherwise classic map | none | Damage above 35 (a level-10 Cool Guy has 25) or statuses; Poison deals 120 - 35 = 85 per tick |
| Lich ("Return of the Lich") | 400 / 40 / 30 | required boss | `RandomSpawnElementEnemyAction`: Skeleton_Enemy x 20, interval 25 (offset 0) -> first wave at enemy turn 26 then every 26; order 2; no VFX | Damage above 40; the waves fill the board with 1-XP Skeletons (5 HP, 10 damage) |
| Armored Lizard ("The Wall of Scales") | 200 / **150** / 30 | required boss | none | Only **piercing** damage (Ghost Ring) or 151+ damage; statuses are blocked by armor too |

Lich waves (computed): 11 waves in 300 turns (enemy turns 26, 52, ..., 286), up to 220 Skeletons, capped by empty cells
(about 148 at start). Without kills the board is full after about 7 waves.

### 2.9 Combat pipeline, exact order
`MapElementDamage.DealDamage(target)` (`Map/MapElementDamage.cs:14-24`):
1. `Damage d = new Damage((int)attacker.Damage.Value, owner = attacker, piercing = false)`.
2. `attacker.OnDealDamageAttempt(d, target)`: artifacts may change `d` (double vs full HP, set Piercing, apply Burn).
3. `target.TakeDamage(d)` (`MapElementHealth.cs:64-83`): if not piercing, `d.Amount = max(|d.Amount| - (int)Armor, 0)`;
   if `d.Amount > 0` and not immune: `target.OnTakeDamageAttempt(d)` (Crown of Survival, Poison Cloak), HP -= amount,
   death if HP <= 0 and not immortal, `OnTakeDamage`; else "resist" (`OnResistDamage`).
4. `attacker.OnDealDamage(dealt)` (Charge Boots reset).
5. If the target is dead: `attacker.OnKillElement(target)` (Vampiric Ring, Bloodlust Talisman).
Death (`MapElementHealth.Die`): `OnDeath` (KillGoal), remove from the map at once, destroy the object next frame
(`_destroyDelay` 0).

Bump (hero turn) = hero `DealDamage(target)`, loot if dead, target `DealDamage(hero)` if it has a Damage stat, then
the target's `MapAction`s. Enemy attack = enemy `DealDamage(hero)`, then hero `DealDamage(enemy)` (no loot).

### 2.10 Cost of a kill (computed, Cool Guy without artifacts or armor items)
Bumps = `ceil(HP / max(heroDamage - Armor, 0))`; HP lost = bumps x `max(monsterDamage - heroArmor, 0)`.

| Monster | L1 (5 dmg, 1 arm, 30 HP): bumps / HP lost | L5 (15, 3, 90) | L10 (25, 5, 150) |
|---|---|---|---|
| Goblin 10/0/5 | 2 / 8 | 1 / 2 | 1 / 0 |
| Skeleton 5/0/10 | 1 / 9 | 1 / 7 | 1 / 5 |
| Spider 20/0/3 | 4 / 8 | 2 / 0 | 1 / 0 |
| Wolf 15/0/7 | 3 / 18 | 1 / 4 | 1 / 2 |
| Zombie 30/0/2 | 6 / 6 | 2 / 0 | 2 / 0 |
| Bear 40/0/20 | 8 / 152 | 3 / 51 | 2 / 30 |
| Golem 30/5/20 | impossible | 3 / 51 | 2 / 30 |
| Ogre 30/0/30 | 6 / 174 | 2 / 54 | 2 / 50 |
| Demon 60/0/40 | 12 / 468 | 4 / 148 | 3 / 105 |
| Evil Mage 20/0/60 | 4 / 236 | 2 / 114 | 1 / 55 |
| Dragon 600/35/20, Lich 400/40/30, Armored 200/150/30 | impossible | impossible | impossible |

DH's balance depends on map items and artifacts: about 10 Armor Upgrades (+10 Armor) make most counters 0; Ghost
Ring (piercing, actually x1.5, 2.17) or Poison Cloak are the realistic boss answers. Inferred arc (not documented in
DH): farm Weak monsters near the centre, collect chests and armor, reach about level 6-8 (50-70 kills inside the 300
turns), then break the boss with an artifact synergy before Doomsday.

### 2.11 Map items and `MapAction`s (`Assets/Scripts/Map/Actions/`, prefabs `Assets/Prefabs/Resources/Items/`)

`MapAction` (abstract): `UseAction(user)` returns success or failure and fires C# and UnityEvents. All three item
prefabs wire `_onActionSuccessful` to `MapElement.Delete` (consumed). Item prefabs carry **no** type tag
(`ItemType.asset` exists but nothing uses it).

| Prefab | Action | Value | Effect |
|---|---|---|---|
| `HealthPotion_Item` | `HealMapAction` | `_healAmount` 10 | Heal 10; `Heal()` does nothing at full HP, but the action still succeeds, so the potion is wasted |
| `ArmorUpgrade_Item` | `ArmorBonusAction` | `_flatArmorBonus` 1 | +1 Armor as a Flat modifier with order 100 and no source: permanent, applied after the level multiplier |
| `TreasureChest_Item` | `ChestOpenAction` | `_lootPool` = `TotalArtifactDatabase` | `GetRandomArtifacts(3, repeatable false, exclude = equipped + pending)` -> choice popup |
| (none) | `GoldMapAction` | `_goldAmount` | +gold, or -gold if negative; **unused** |
| `Rock_Obstacle`, `Tree_Obstacle` | none | | `ObstacleType` tag only; identical apart from the sprite |

### 2.12 Status effects (`Assets/Scripts/Status/`, assets `Assets/ScriptableObjects/Status/`)

`MapElementStatus` holds `Dictionary<Status, int stacks>`; `ApplyStatus(status, n)` adds n stacks (uncapped).
On every phase change every status runs `UpdateStatus`. `DamageStatus.UpdateStatus`: if the phase is `_triggerPhase`
and the current owner is the holder's side, deal the damage once and remove 1 stack.

`DamageStatus._damageType`: FLAT (`_damage`), TOTAL_HEALTH_PERCENTAGE (`MaxHealth * _damage`),
CURRENT_HEALTH_PERCENTAGE (`CurrentHealth * _damage`), ARMOR_PERCENTAGE (`Armor * _damage`), DAMAGE_PERCENTAGE
(`Damage * _damage`); the result is cast to int and dealt as a normal, non-piercing, ownerless `Damage`.

| Asset | Type | `_damage` | `_triggerPhase` | Per tick |
|---|---|---|---|---|
| `BurnStatus` | FLAT (0) | 2 | END (3) | 2 - Armor |
| `PoisonStatus` | TOTAL_HEALTH_PERCENTAGE (1) | 0.2 | END (3) | int(20 % of max HP) - Armor |

Applied only by artifacts: Flame Boots, Flame Gloves (Burn), Poison Cloak (Poison). Status kills give no XP or loot.

### 2.13 Stat model (`Assets/Scripts/CharacterStats/CharacterStat.cs`, `StatModifier.cs`)
Kryzarel's `CharacterStat` (the same model DD uses, per `dd_stats_progression.md` 2.5):
```
value = BaseValue
for mod in modifiers sorted by Order (stable):
    Flat:        value += mod.Value
    PercentAdd:  sum consecutive PercentAdd, then value *= 1 + sum
    PercentMult: value *= 1 + mod.Value
return Math.Round(value, RoundDigits)          // RoundDigits 0 on entities, banker's rounding
```
DH ordering in practice: level PercentMult (order 0) -> artifact Flat (1) -> artifact PercentAdd (2) -> artifact
PercentMult (3) -> map-item Flat (100). Modifiers are removed by source (`RemoveAllModifiersFromSource`). DH entities
have only three stats: `MaxHealth`, `Armor` (on `MapElementHealth`) and `Damage` (on `MapElementDamage`).

### 2.14 Artifacts (all 18; `Assets/Prefabs/Resources/Artifacts/`, scripts `Assets/Scripts/Artifacts/ArtifactBehaviour/`)

The brief mentions 19 behaviours: the folder holds **18 behaviour scripts** (the 19th script in `Artifacts/` is the
abstract base `Artifact.cs`; `ArtifactDatabase.cs` is the 20th file). Each behaviour is used by exactly one prefab, and
all 18 are in `TotalArtifactDatabase.asset` (IDs 1-18).

Mechanics: `Artifact` (MonoBehaviour) has `ID`, `_artifactName`, `_artifactIcon`, `_artifactDescription`,
`Equip(owner)` and `Unequip(owner)`. Equipping **instantiates a copy** under the hero; `Equip` subscribes to the
owner's events and adds stat modifiers; `Unequip` must undo both. 8 slots on the hero.

| ID | Prefab / name | Script | Data | Exact effect (code) | Hook | Notes |
|---|---|---|---|---|---|---|
| 1 | AncientCloak / Ancient Cloak | `ArmorPerRoundArtifact` | `_armorPerRound` 5 | Armor + 5 x (CurrentRound + 1), Flat order 1: 5, 10, ..., 30 | `TurnData.OnRoundStart` | Text: "Get Armor equal to 5 times the current round." The description appends the current bonus in red |
| 2 | ChargeBoots / Charge Boots | `MoveChargesDamageArtifact` | `_damagePerStep` 2 | Damage + 2 per successful step (Flat 1); reset to 0 after any `DealDamage`, including blocked hits and counters | `MapElement.OnMoved`, `OnDealDamage` | "Each time you move, gain 2 Damage. Resets on Attack." |
| 3 | CrownOfSurvival / Crown of Survival | `DeathProtectionArtifact` | none | Once: if a hit's damage after armor >= current HP, survive at 1 HP, then the artifact unequips itself | `OnTakeDamageAttempt`, `OnTakeDamage` | "When dying, don't, then this Artifact disappears." The HUD slot is not refreshed |
| 4 | EmperorWill / Emperor's Will | `LevelUpDamageAreaArtifact` | range 1, flat 0, `_healthMultiplierDamage` 1 | On level up, every element with health in the 8 surrounding cells takes current HP x 1 (non-piercing, owner hero) | `MapElementLevel.OnLevelUp` | "When levelling up, adjacent Enemies take damage equal to your current health." Kills give no XP |
| 5 | EyeOfNature / Eye of Nature | `HealWhenNextToTypeArtifact` | `_healPerTile` 5, [ObstacleType] | At PLAYER STANDBY, heal 5 per obstacle in the 8 surrounding cells (one heal per obstacle) | `TurnData.OnPhaseChange` | "Heal 5 damage for each adjacent Obstacle at the start of your turn." Up to 40 per turn |
| 6 | FlameBoots / Flame Boots | `StatusAreaOnWalkArtifact` | ADJACENT, Burn, 1 stack | After each step, +1 Burn to every entity in the 4 orthogonal neighbours | `OnMoved` | "Appy burn to enemies around you when moving." (typo in data) |
| 7 | FlameGloves / Flame Gloves | `StatusAreaOnAttackArtifact` | Burn, 1 stack, range 1 | On every hero damage attempt, +1 Burn to every entity in the 8 surrounding cells (target included) | `OnDealDamageAttempt` | Also fires on the hero's counter-hits |
| 8 | FortressHelmet / Fortress Helmet | `ArmorIncreasesDamageArtifact` | `_armorConversionMultiplier` 0.5 | Damage + Armor x 0.5 (Flat 1), recomputed when Armor changes | `Armor.OnValueChanged` | "You gain Damage equal to half of your Armor value." |
| 9 | GhostRing / Ghost Ring | `PiercingDamageArtifact` | `_allDamageMultiplier` 0.5 | Every hero hit is Piercing; Damage gets PercentMult **+0.5 (x1.5)**, order 3 | `OnDealDamageAttempt` | Text says "reduced by 50%": sign bug, the code **raises** damage 50 % |
| 10 | InteligenceCloak / Inteligence Cloak | `ArmorPerLevelArtifact` | `_armorPerLevel` 5 | Armor + 5 x level (Flat 1) | `OnLevelUp` | "Get Armor equal to your level times 5." |
| 11 | MaxHealthPerKill / Bloodlust Talisman | `KillsRaisesMaxHealthArtifact` | flat 1, percent 0, filter [] | Max HP + 1 per kill by the hero's `DealDamage` (Flat 1; HP % kept) | `OnKillElement` | "For each enemy you kill, add 1 to your Max Health." With a filter the code never updates the bonus (bug) |
| 12 | NatureProtection / Nature's Protection | `ArmorPerAdjacentTileArtifact` | `_armorPerTile` 10, [ObstacleType] | Armor + 10 x obstacles in the 8 surrounding cells (Flat 1) | Equip and `OnMoved` only | "Get Armor equal to the number of obstacles around you times 10." Up to +80 |
| 13 | PerseveranceBracelet / Perseverance Bracelet | `FlatExperiencePerRoundArtifact` | flat XP 0, `_levelUp` 1 | At each round start, `LevelUp()` for free | `OnRoundStart` (turns 51, 102, 153, 204, 255) | "Level Up at the end of each Round for free." Up to +5 levels |
| 14 | PoisonCloak / Poison Cloak | `StatusWhenAttackedArtifact` | Poison, 1 stack | When the hero takes > 0 damage from an owned source, +1 Poison on that attacker | `OnTakeDamageAttempt` | "Apply Poison to attacking enemy." Counters count: the strongest boss tool (Dragon 85 per tick) |
| 15 | PulsatingHeartRing / Pulsating Heart Ring | `HealingIncreasesDamageArtifact` | `_flatIncrease` 1 | Damage + 1 per heal event, permanent (Flat 1) | `MapElementHealth.OnHeal` | "Gain 1 Damage each time you heal." Heals at full HP do not count; Eye of Nature counts per obstacle |
| 16 | StealthGloves / Stealth Gloves | `ExtraDamageToFullHealthArtifact` | flat 0, `_multiplier` 2 | If the target is at 100 % HP: damage x 2 (+0), before armor | `OnDealDamageAttempt` | "Enemies with full health take double damage." |
| 17 | TitanGloves / Titan Gloves | `AttackDestroyTypeArtifact` | [ObstacleType] | Bumping an obstacle deletes it (turn spent, hero stays) | `MapElement.OnInteractWithElement` | "Destroy obstacles you interact with." |
| 18 | VampiricRing / Vampiric Ring | `KillHealArtifact` | `_healAmount` 5 | Heal 5 when the hero's `DealDamage` kills | `OnKillElement` | "When slaying an enemy by attacking, heal 5 life." |

Acquisition: chests only (about 10 per map). `MapElementDrops._artifactDrop` (fixed monster drops, pending popup
"Equip/Replace" or Discard) exists but no monster uses it. Debug: console command `giveItem <ArtifactPrefabName>`
(`Assets/Scripts/CustomConsoleCommands.cs`).

### 2.15 Type tags and databases
- `MapElementType` assets (`ScriptableObjects/MapElementTypes/`): `EnemyType` (all monsters and bosses; queried by
  `EnemyController`), `PlayerType` (both heroes; Ogre targets), `ObstacleType` (rocks and trees; artifacts 5, 12, 17),
  `ItemType` (unused). Types are an array per element; matching is "any shared tag".
- `MapElementDatabase` assets (`ScriptableObjects/MapElementDatabases/`): EnemyWeak (Goblin, Skeleton, Spider, Wolf,
  Zombie), EnemyAverage (Bear, Golem, Ogre), EnemyStrong (Demon, EvilMage), EnemyBoss (Dragon), Items (ArmorUpgrade,
  HealthPotion, TreasureChest), Obstacles (Rock, Tree), PlayerCharacter (Player_Entity, SecondPlayer_Entity). Lists are
  baked with an editor context menu ("Load MapElements") from `Resources/<path>`.

### 2.16 Timings and juice numbers
| Item | Value | Where |
|---|---|---|
| Step tween | 0.2 s OutQuint | `Map/MapElement.cs:86` |
| Bump tween | 0.1 s to 75 %, hit at apex, 0.2 s back; `NextPhase` after the return | `MapElement.cs:99-116` |
| Auto phases | 6 per round trip x 0.02 s | `GameController.cs:82` |
| Ogre attack wait | 0.8 s (`_actionTime`) | `Ogre_Enemy.prefab` |
| Enemy moves | not awaited (time 0): the hero may act while monsters still slide | `EnemyController.cs` |
| Hover (cell under cursor, rounded by cell pitch; hero excluded) | frame: rotation velocity +-0.8 x 150 = +-120 deg/s on a spring k 150, drag 10; sprite: scale velocity -3 on a spring k 150, drag 10; sprite position follows a target with k 800, drag 40; sprite rotation spring k 600, drag 16 | `Map/MapElementSprings.cs:24-33`, `Map/MapElementSelector.cs`, `MapElement.prefab` |
| Spring integrator | `v += (k (target - x) - c v) dt; x += v dt` (rotation impulses x150) | `Plugins/AllIn1SpringsToolkit/Scripts/BaseSprings/SpringLogic.cs:20-33`, `SpringRotation.cs:394-398` |
| Hover result (computed) | about 6 deg frame wobble peaking at 0.1 s; sprite dips to about 0.85 scale; settles in about 0.6 s | |
| Artifact slot hover | rotation velocity 0.5 (x150 = 75 deg/s), target scale 1.2, back to 1 on exit | `UI/Artifacts/ArtifactSlotUI.cs` |
| Tooltip | 0.2 s hover delay, 0.2 s fade, scale velocity +3 on open, pivot follows the cursor | `UI/Tooltip/*.cs` |
| Damage feedback | position shake (speed 20, range 0.3), flicker 0.2 s (period 0.1), Cinemachine impulse (velocity 5, 5), freeze frame 0.02 s, life label colour and size punch, 1 blood decal, small blood particles | `MapElementEntity.prefab` `DamageFeedback` |
| Death feedback | same plus 3 blood decals and big blood particles | `DeathFeedback` |
| Block feedback (0 damage) | flicker, impulse, freeze frame 0.02 s, label punch, shader controller, scale shake (speed 40, range 0.06) | `BlockFeedback` |
| Number pops | Damage, Healing, Experience, LevelUp (DamageNumbersPro); "Blocked" pop not assigned | `MapElementEntityNumberPop.cs` |

### 2.17 Known bugs and quirks (do not port by accident)
1. `MoveEnemyAction` draws a random index but iterates `_possibleDirections[i]`: wandering always tries left first
   (`Enemy/MoveEnemyAction.cs:18-27`).
2. Ghost Ring: description "reduced by 50%", code PercentMult +0.5 = x1.5 (`PiercingDamageArtifact.cs:13`).
3. `TurnData.StartGame` does not reset `_currentRound` or `_roundTurnNumber` (SO state survives scene reloads in a
   build): Ancient Cloak and Perseverance Bracelet misbehave in a second run.
4. Round off-by-one: a round starts when the counter **exceeds** 50, i.e. at turns 51, 102, 153, 204, 255, while the
   timeline draws 6 equal 50-turn sections.
5. An empty goal list counts as "all complete": a map without a `Goal` is won at the first END phase.
6. Kills during an enemy's own attack (hero counter), by statuses or by Emperor's Will give no XP or gold.
7. Counter-damage applies even when the bump killed the target.
8. Health potions and the healing skill are spent at full HP.
9. `KillsRaisesMaxHealthArtifact` with a type filter never updates the bonus (early `return`).
10. `AttackTypeAroundEnemyAction` indexes `_targetList[0]` without checking for an empty list, and in FIRST mode keeps
    stale targets between turns (harmless for the Ogre: one possible target).
11. `MapElementStatus.UpdateAllStatus` iterates by index while statuses may be removed: one status can skip a tick.
12. `MapElementInventory.SelectArtifact` (base) adds the artifact twice (overridden on the hero).
13. `MapElementDatabase.LoadMapElements` / `ArtifactDatabase.LoadArtifacts` overwrite the list per path: only the
    last resources path counts.
14. Moving into the map edge hides the mouse arrow buttons until the next keyboard move (`OnPlayerMoveStarted` fires
    without a phase change).
15. Every boss shows "Dragon" on the minimap; the "Blocked" number pop is unassigned; `PlayerSkill.UseSkill` checks
    neither readiness nor phase (the HUD button only gates readiness, so the skill works during the enemy phase).

### 2.18 Goals, timer and end checks (exact)
- `Goal` (`Assets/Scripts/Goals/Goal.cs`, abstract MonoBehaviour): `_setupOnStart` (true), `_requiredAmount` (1),
  `_description`. `SetupGoal()` creates `new GoalTracker(this)` and registers it in the static
  `GameController.Goals` list (`AddGoal`, which also relays `OnProgressChange` to `GameController.OnGoalsUpdated`).
- `GoalTracker` (`Goals/GoalTracker.cs`): `Progress`, `Total` (= `_requiredAmount`), `Description`,
  `IsCompleted = Progress >= Total`; `AddProgress(n = 1)` raises `OnProgressChange` and, when reached, `OnComplete`.
- `KillGoal` (`Goals/KillGoal.cs`): on **its own** element's `OnDeath`, `AddProgress()`. One tracker per component,
  so "kill 5 wolves" across 5 elements is not expressible without a shared tracker.
- `InteractGoal` (`Goals/InteractGoal.cs`): empty MonoBehaviour template (not even derived from `Goal`).
- Turn counter (`TurnData.NextPhase`): `TurnNumber++` and `RoundTurnNumber++` when ENEMY END hands over to PLAYER
  START; when `RoundTurnNumber > 50`: `CurrentRound++`, `RoundTurnNumber = 0`, `OnRoundStart`.
- End checks (`GameController`):
```
every phase change except ACTION, after 0.02 s:
    if owner == PLAYER and phase == END and not game over:
        if every tracker IsCompleted: EndGame(win)        // an empty list counts as complete
        elif TurnNumber >= MaxTurns:  EndGame(loss)       // time-out
    NextPhase()
hero OnDeath: EndGame(loss) unless already over
```
- `TurnTimerUI`: at game start "Turn: 0", "Doomsday\n{MaxTurns}" and one timeline section per round; at each PLAYER
  START "Turn: {TurnNumber}" and pointer y = -(timeline height) x TurnNumber / MaxTurns.
- `GameOverPanelUI` reason: `TurnNumber >= MaxTurns` -> "Too late! The world is already lost"; else hero dead -> "You
  Died". Victory panel: "VICTORY". Both offer Restart.

---

## 3. Code map

DH game code: `Assets/Scripts`, about 6,500 lines in total (UI included), global namespace, C# 9, Unity 6. Content is
in prefabs and ScriptableObjects. BE is Godot, so nothing is copied verbatim; the port takes rules, data and a few
small algorithms.

### 3.1 Simulation and rules (lines)
| File | Lines | Responsibility | Depends on |
|---|---|---|---|
| `TurnData.cs` | 89 | Turn/phase state machine (SO), rounds, `MaxTurns`, events `OnGameStart`, `OnRoundStart`, `OnPhaseChange` | none |
| `GameController.cs` | 122 | Scene bootstrap, auto-advance of phases, win/loss, static goal list | MapData, TurnData, PlayerController, MapPresetData |
| `Map/MapData.cs` | 223 | Grid dictionary (SO), bounds, insert/move/remove, empty cells, square and orthogonal neighbourhood helpers, `OnMapElementInserted` | PathFinder |
| `Map/MapElement.cs` | 127 | Grid occupant: name, description, type tags, owner side, step and bump tweens, events | MapData, DOTween |
| `Map/MapElementHealth.cs` | 165 | Max Health and Armor stats, `TakeDamage`, `Heal`, immunity, death; `Damage` and `Heal` classes | CharacterStat |
| `Map/MapElementDamage.cs` | 25 | Damage stat, `DealDamage` with events | MapElementHealth |
| `Map/MapElementLevel.cs` | 68 | XP, level, stat curve | Health, Damage |
| `Map/MapElementWallet.cs` | 40 | Gold | none |
| `Map/MapElementDrops.cs` | 34 | XP, gold and artifact drops on kill | Level, Wallet, Inventory |
| `Map/MapElementInventory.cs`, `MapElementEquipment.cs` | 32, 42 | Pending artifacts, equipped artifacts | Artifact |
| `Map/MapElementStatus.cs` | 83 | Status stacks, per-phase update | TurnData, Status |
| `Map/MapElementType.cs`, `MapElementDatabase.cs`, `MapElementIcon.cs`, `MapPresetData.cs` | 9, 31, 10, 13 | Tags, prefab lists, minimap icon, preset | none |
| `Map/PathFinder.cs` | 175 | A*-like 4-way search | MapData |
| `Map/Generators/MapGenerator.cs` | 97 | Abstract generator, bounds, spawn helpers | MapData |
| `Map/Generators/MapGeneratorClassic.cs` | 163 | Boss, obstacle, item and tiered enemy placement | MapElementDatabase |
| `Map/Actions/*.cs` | 6-28 each | `MapAction` base + Heal, Gold, ArmorBonus, ChestOpen | Health, Wallet, Inventory, ArtifactDatabase |
| `Enemy/EnemyController.cs` | 91 | Runs all enemy actions by order | EnemyAction, MapData, TurnData |
| `Enemy/EnemyAction.cs` | 72 | Interval, offset, order, time, conditions | Condition |
| `Enemy/*EnemyAction.cs` (6) | 24-53 each | Move, Chase, Flee, AttackTypeAround, RandomSpawn, AreaSpawn | PathFinder, PlayerController statics |
| `Conditions/*.cs` (3) | 8-22 each | Condition base, PlayerDistance, TypeAdjacent | MapData |
| `Goals/*.cs` (4) | 16-38 each | `Goal`, `GoalTracker`, `KillGoal`, `InteractGoal` (empty stub, not a `Goal`) | GameController |
| `Player/PlayerController.cs` | 113 | Spawn, move, bump resolution, loot, statics `Element`, `PlayerPosition`, `PlayerPrefab` | MapData, TurnData |
| `Player/PlayerInput.cs`, `PlayerInputButton.cs`, `PlayerButtonVisual.cs` | 168, 49, 45 | Keyboard/gamepad and the 4 mouse buttons | Input System |
| `Player/PlayerSkill.cs`, `PlayerSkills/HealingPlayerSkill.cs` | 58, 9 | Cooldown skill base, heal 20 | TurnData (via `Resources.Load`) |
| `Player/PlayerMapElementInventory.cs`, `PlayerEvents.cs` | 11, 44 | Chest choice event; UnityEvents for hero hit/heal/attack | |
| `Status/Status.cs`, `DamageStatus.cs` | 14, 79 | Status SO base, DoT types | MapElementStatus |
| `CharacterStats/CharacterStat.cs`, `StatModifier.cs` | 126, 28 | Kryzarel stat model | none |
| `Artifacts/Artifact.cs`, `ArtifactDatabase.cs` | 22, 75 | Artifact base, pool with exclusions | |
| `Artifacts/ArtifactBehaviour/*.cs` (18) | 25-57 each | The 18 effects in 2.14 | owner component events |

### 3.2 Presentation
| File | Lines | Role |
|---|---|---|
| `Map/MapElementSprings.cs`, `Map/MapElementSelector.cs` | 34, 49 | Hover detection by grid rounding and the spring wobble |
| `Map/MapElementEntityLabels.cs`, `MapElementEntityNumberPop.cs` | 131, 55 | Card numbers, status icons, number pops |
| `UI/HUD/*.cs` (9) | 31-67 | Timer, goals, skill, bars, labels, coordinates |
| `UI/LevelSelection/*.cs` (4) | 24-92 | Boss list (locked buttons), character panel |
| `UI/Map/MapPanelUI.cs`, `MapIconUI.cs` | 98, 22 | Minimap of icon-bearing elements |
| `UI/Artifacts/*.cs` (8) | 36-72 | Choose-1-of-3, added, replace, slots |
| `UI/EndGame/*.cs`, `UI/Pause/PausePanelUI.cs`, `UI/PanelUI.cs` | 25-193 | End panels, pause, panel stack |
| `UI/Tooltip/*.cs` (7) | 12-66 | Tooltip system and triggers |
| `Camera/CameraController.cs`, `Misc/DecalSpawner.cs`, `Scene/*.cs` | 65, 32, 7-76 | Camera spring zoom and confiner, blood decals, scene transitions |

### 3.3 Data
- Prefab chain: `Prefabs/MapElements/MapElement.prefab` (card visuals, `MapElement`, `MapElementSprings`) ->
  `MapElementEntity.prefab` (adds Health, Damage, Level, Wallet, Equipment, Inventory, Drops, NumberPop, Status,
  labels, MMF feedbacks, blood decals) -> `Enemy.prefab` (EnemyType) -> `Enemy_Weak/Average/Strong/Boss.prefab`
  (tier behaviour or icon) -> `Prefabs/Resources/Enemy*/<monster>.prefab`. Heroes: `MapElementEntity` ->
  `Prefabs/Resources/Player/*.prefab`. Items and obstacles: `MapElement` -> `Item.prefab` / `Obstacle.prefab` ->
  `Prefabs/Resources/{Items,Obstacles}/*.prefab`. Artifacts: `Prefabs/Artifact.prefab` ->
  `Prefabs/Resources/Artifacts/*.prefab`.
- ScriptableObjects: `ScriptableObjects/{MapPresets, MapGenerators, MapElementDatabases, ArtifactDatabases,
  MapElementTypes, Status, Resources}`.
- Scenes: `Assets/Scenes/{MainMenu, LevelSelection, Game}.unity`.

### 3.4 Event hooks DH exposes (the vocabulary behind every artifact; useful for BE passives)
- `MapElement`: `OnMoved`, `OnInteractWithElement(target)`, `OnSetup`, mouse enter/exit.
- `MapElementHealth`: `OnTakeDamageAttempt(Damage)` (mutable, after armor), `OnTakeDamage(int)`, `OnResistDamage`,
  `OnHealAttempt(Heal)`, `OnHeal(int)`, `OnHealthChange`, `OnDeath(element)`, immunity toggles.
- `MapElementDamage`: `OnDealDamageAttempt(Damage, target)` (mutable, before armor), `OnDealDamage(int)`,
  `OnKillElement(target)`.
- `MapElementLevel`: `OnLevelUp`, `OnExpAdd(int)`. `TurnData`: `OnGameStart`, `OnRoundStart`, `OnPhaseChange`.
- `MapData.OnMapElementInserted`, `GoalTracker.OnProgressChange/OnComplete`, `GameController.OnGoalsUpdated/OnGameEnded`.

### 3.5 What a port would take
Small, engine-independent pieces worth re-implementing in BE's core (GDScript): the corruption counter and stage
events (`TurnData`), the goal list (`GoalTracker`), the boss preset record (`MapPresetData`), the distance-band spawn
rules (as design data, not code), the spring integrator (8 lines), the DoT damage types (`DamageStatus`), the 18
artifact rules as passive-ability specs, and the monster roster numbers as relative ratios. Everything else (MonoBehaviour
composition, ScriptableObject runtime state, DOTween/Feel/Cinemachine wiring, PathFinder, the bump combat) is replaced
by DD systems.

---

## 4. Coupling to dropped features (and how to cut it)

DH has none of DD's dropped meta features (guilds, market, colosseum, profiles, floors...). Its couplings that BE must
cut are to DH-specific systems that BE replaces:

| DH coupling | Where | How to cut / what to keep |
|---|---|---|
| **Artifacts** (replaced by DD's Diablo-like inventory) | `Map/Actions/ChestOpenAction.cs`, `MapElementInventory`, `MapElementEquipment`, `PlayerMapElementInventory`, `MapElementDrops._artifactDrop`, `UI/Artifacts/*`, `ArtifactDatabase`, `CustomConsoleCommands.giveItem`, the 8 HUD slots | Chests become DD chests. Keep `ArtifactDatabase.GetRandomArtifacts(n, repeatable, exclude)` as a pattern for trader stock and quest reward choices; keep the choose-1-of-3 popup as a quest-reward UI pattern; turn the 18 effects into character passives (5.4) |
| **Bump-trade combat** (replaced by DD combat) | `PlayerController.ResolveInteraction`, `AttackTypeAroundEnemyAction.HandleInteraction` | Drop the automatic counter. Keep "loot on kill" and "use the target's interactions on bump" (chests, fountains, NPCs). A retaliation trait can come back as a passive (thorns) |
| **One skill per character** | `PlayerSkillUI`, `PlayerSkillTooltipTrigger`, `PlayerSkill`, one HUD button in `Game.unity` | Replaced by DD's skill bar and skill definitions (5.7) |
| **4-way movement and 4 mouse buttons** | `PlayerInput.MoveInput`, `PlayerInputButton`, `MoveEnemyAction`, `PathFinder` | Replaced by DD's 8-way movement and click-to-travel (`dd_turns_movement.md`) |
| **Fixed 21 x 21 map** | camera confiner, `MapPanelUI` normalisation over the full bounds, Flee-to-corner target, `GetAllEmptyPositions` and `PathFinder.CreateMapTiles` over every cell, `EnemyController` running every monster every turn | BE needs chunked or region-based spawning, local AI activation and a proper A* (DD's or Godot's `AStarGrid2D`) |
| **Per-axis distance bands** | `MapGenerator.GetPositionsBetweenRange` | Replace by radial rings plus biome regions; keep the idea "danger grows with distance from the centre" |
| **ScriptableObject runtime state and statics** | `MapData`, `TurnData`, `GameController.SelectedMap`, `PlayerController.PlayerPrefab/Element/PlayerPosition` | BE keeps run state in DD's core run object; the selected boss and character pass through the game flow autoload |
| **Level selection screen** | `LevelSelectionUI`, `LevelButtonUI` (10 buttons, 7 "Locked") | Not dropped: becomes BE's Boss Selection (add Random); the character panel gains difficulty and the ability list |
| **Unity plugins** | DOTween, Feel (MMF), AllIn1 Springs, DamageNumbersPro, Cinemachine, Easy Save | Godot tweens plus a small spring helper; DD's replay/visual events for hit feedback |

Reusable building blocks hiding in unused or stub DH code:
- `FleeFromPlayerEnemyAction` (unused): the seed for BE's fleeing creatures.
- `AreaSpawnElementEnemyAction` (unused): spawn around self with a chance and a cap: the seed for the Lovecraftian
  boss's tentacles and for summoners.
- `RandomSpawnElementEnemyAction` (Lich): world-wide spawn waves.
- `PlayerDistanceCondition` / `TypeAdjacentCondition`: "hunt when within R" and "react when next to type X" (for
  illumination conversion near tentacles).
- `InteractGoal` (empty stub) and `MapGeneratorClassic._uniqueElementDatabase` (never read): DH's own placeholders
  for "interact with something" objectives and per-map unique elements, i.e. BE's required structures.
- `GoldMapAction` and `MapElementWallet` (gold collected, never spent): BE traders give gold a use.

---

## 5. Recommendations for Boss Extermination

### 5.1 Reuse as-is (rules and data, re-implemented in GDScript)
- **Corruption timer = DH's Doomsday**: a hard turn budget per boss preset, a loss screen worded like DH ("Too late! The
  world is already lost"), the hero spawning at the centre, the boss far away. Keep DH's two loss causes (time, death)
  and its check order (win before time-out at the end of the hero's turn). Fix bugs 3 and 4 (reset counters per run;
  stage boundaries at exact multiples).
- **Timeline UI**: a vertical (or horizontal) bar split into stages with a moving pointer and "Turn N / max". It reads
  well and fits a "boss takes over the world" fantasy.
- **Objective list** (`GoalTracker` model): a HUD list "objective - progress/total", win when all required ones are
  complete. Keep it data-driven, but guard against an empty list (bug 5).
- **Danger by distance from the centre**: weak creatures and items near the spawn, strong ones and the boss far away.
  DH's numbers (items within 7 of 10, strong and boss beyond 3 of 10) give a baseline: items inside the inner 70 % of
  the radius, strong and boss outside the inner 30 %.
- **Hover springs** on every grid occupant (2.16): rotation kick of the frame toward the cursor side plus a sprite
  squash, both underdamped (k 150, c 10). The integrator is 8 lines; port it as a reusable `Spring` helper and apply it
  to 128-px sprites. Include the hero (DH excludes it) only if it does not fight the move animation.
- **Hit feedback recipe** (2.16): 0.02 s freeze frame, small camera impulse, flicker, number pops, blood decals. A
  distinct, lighter "blocked" feedback.

### 5.2 Adapt
- **Turn budget for an open world.** DH: 300 turns for 441 cells and a boss 13 steps away on average, with about 66 %
  of cells occupied; since a kill costs 1-6 bumps plus a step or two, a run fits roughly 100 kills at most (estimate)
  out of 210 monsters. BE's world is far larger and every action costs a turn in DD, so set the budget from a target
  play time (for example "expected travel to the boss + N encounters + quests") rather than copying 300. Keep DH's **6 stages** as escalation points (spawn waves, warnings, boss buffs), and add
  warnings DH never had (stage change banner; 75 % and 90 % alerts; music shift).
- **Per-boss map rules.** DH's generators differ only by the required boss. BE's `BossDef` should hold: name,
  description, sprite, max turns, stage count, required structures (count, type, placement band), exclusive biome,
  chest multiplier, spawn-pool overrides, boss stage events. DH's `_uniqueElementDatabase` and `InteractGoal` show the
  author already wanted this.
- **Lich King**: DH's Lich spawns 20 Skeletons anywhere every 26 turns and, without kills, fills the map by wave 7. For BE: spawn
  around unexplored or distant areas (never in view), scale the count per corruption stage, cap the undead population,
  and let undead become hostile hunters in later stages. Reuse BE sprites Skeleton (Monster_2) and Zombie (Monster_9).
- **Armored Lizard**: DH's version (150 armor vs about 25 damage) forces piercing damage. DD armour is a 5 % cut per
  point capped at 50 % (`dd_combat.md` 2.3), so "flat armor wall" does not translate. Options: a damage-absorbing
  plate pool that regenerates unless broken by a specific mechanic (piercing, fire, structures), very high armour at the
  50 % cap plus a "Plated" passive, and the brief's "cold presence" as an aura condition (chill/slow). Keep "little
  life" (DH gave it the lowest boss HP, 200).
- **Red Dragon** ("default boss with no quirks" in DH, highest HP 600, lowest damage 20): proposal in 5.6.
- **Monster dispositions.** DH content shows what most "monsters" are in practice: passive creatures that fight back
  (all but the Ogre). Map DH's AI to BE's four dispositions: hostile hunter = Ogre (perception radius 2 in DH; DD's
  perception is richer, see `dd_enemy_ai.md` 1.2); passive that fights back = DH default; passive that flees when
  attacked or when the hero is near = `FleeFromPlayerEnemyAction` (flee away from the hero, not to a fixed corner).
- **Map items**: Health Potion -> DD consumable (red potion sprite Monster_17) picked up into the bag; Armor Upgrade
  -> a rare permanent-bonus shrine or item; fountains = a reusable `HealMapAction`-like interaction that restores HP
  and mana/energy (with a cooldown or single use; DH potions are single-use and wasted at full HP, avoid that).
- **Obstacles**: DH makes them matter (Eye of Nature heals, Nature's Protection armor, Titan Gloves break them). In an
  open world with forests and rocks, keep them as terrain that abilities can exploit.
- **Map panel -> world map**: DH shows the boss and the hero from turn 0. BE's revealed-as-explored world map can still
  pin the boss (or its region) from the start if the design wants a clear goal; see question 3.
- **Character selection**: DH shows name, description, sprite, HP/Armor/Damage. Add difficulty, the attribute
  spread and the ability list with unlock levels.

### 5.3 Drop
- The bump-trade combat (automatic counter on every hit), 4-way movement, the 4 mouse buttons, `PathFinder`,
  `EnemyController`'s global per-turn sweep and DH's interval-based action timers (use DD's AI and turn order).
- DH's XP model (1 XP per kill, 10 per level, x5 stat curve): replaced by DD levels, attributes and auto-allocation
  (`dd_stats_progression.md`).
- Artifacts as items, the 8 artifact slots, choose-1-of-3 chests (BE uses DD items; keep the popup only as a pattern).
- `MapElementDatabase` baking by context menu, ScriptableObject runtime state, static cross-scene fields.

### 5.4 DH artifacts as BE character passives (items grant no skills in v1, so passives carry these ideas)
| DH artifact | BE passive idea | Fits |
|---|---|---|
| Crown of Survival | Second Wind: once per run (or per long cooldown), survive a lethal hit at 1 HP | tank, beginner character |
| Vampiric Ring | Bloodthirst: heal X (or % of max HP) on kill | melee bruiser |
| Bloodlust Talisman | Trophy Hunter: +1 max HP per kill, capped | long-run scaling |
| Charge Boots | Momentum: + damage per step since the last attack, capped, reset on attack | mobile skirmisher |
| Stealth Gloves | Ambush: first hit on an undamaged target deals double damage | rogue |
| Ghost Ring | Armor Breaker: attacks ignore part of the target's armour (counter to the Armored Lizard) | precise fighter |
| Fortress Helmet | Bulwark: + damage equal to a share of armour | knight |
| Inteligence Cloak | Seasoned: + armour per level | knight |
| Nature's Protection | Forest Guard: + armour per adjacent tree or rock | ranger, druid |
| Eye of Nature | Rooted Healing: heal at the start of the turn per adjacent tree | druid |
| Titan Gloves | Breaker: bumping a rock or tree destroys it (open-world traversal and shortcuts) | brute |
| Flame Boots | Ember Steps: moving next to enemies applies Burn | fire caster |
| Flame Gloves | Searing Strikes: attacks apply Burn around the hero | fire melee |
| Poison Cloak | Venom Skin: attackers get Poison (thorns that scale with their max HP) | tank |
| Pulsating Heart Ring | Hungry Heart: permanent + damage per heal received, capped | healer hybrid |
| Emperor's Will | Ascension Nova: on level up, damage around the hero | any; level-up juice |
| Perseverance Bracelet | Against the Clock: gain a free level (or attribute points) at each corruption stage | catch-up mechanic |
| Ancient Cloak | Last Stand: + armour per corruption stage | ties defence to the timer |

The DH healing skill (20 HP every 5 turns, free action) maps to an active "Second Breath" heal with a cooldown; in DD
it should cost the turn.

### 5.5 DH roster mapped to BE sprites
| DH monster (HP/Armor/Damage, role) | BE sprite | Suggested BE disposition |
|---|---|---|
| Goblin (10/0/5, carries 5 gold) | Monster_1 goblin with coin sack | flees when attacked; gold or loot piñata |
| Skeleton (5/0/10, Lich spawn) | Monster_2 skeleton spearman | Lich minion; reach-2 spear attack fixes "no ranged" |
| Spider (20/0/3) | Monster_10 skull-bodied spider | passive, poison bite |
| Wolf (15/0/7) | no sprite | cut, or replace by Monster_7 rat king |
| Zombie (30/0/2, gold 5) | Monster_9 zombie; illuminated Monster_24 | Lich minion, slow hunter |
| Bear (40/0/20) | Monster_5 owlbear; Monster_21 pale owlbear for a cold biome | passive that fights back hard |
| Golem (30/5/20, armored) | Monster_4 bronze living armor | passive, high armour |
| Ogre (30/0/30, the hunter) | Monster_3 green ogre brute | hostile hunter |
| Demon (60/0/40) | Monster_6 red winged imp/gargoyle | hostile, flying or teleport |
| Evil Mage (20/0/60, glass cannon) | Monster_11 red-robed wizard; illuminated Monster_25 | hostile ranged caster |
| Dragon / Armored / Lich bosses | boss_1 / boss_2 / boss_3 | see 5.6 |
| Health Potion, Treasure Chest | Monster_17 red potion; Monster_19/20 chests (Monster_16 mimic as a chest trap) | items |

DH ratios worth keeping as tuning anchors: weak monsters trade low HP for high damage or the reverse (Skeleton 5/10,
Zombie 30/2), the strong tier has a tank (Demon 60/40) and a glass cannon (Evil Mage 20/60), and boss HP is about
3-12 times a strong monster's (200-600 vs 20-60).

### 5.6 Boss seeds from DH
- **Lich King** (DH: 400 HP, 40 armor, 30 damage, waves of 20 Skeletons every 26 turns): keep the waves as the core
  mechanic but escalate by corruption stage (stage 1 small packs near graveyards, later hunters everywhere), add a
  population cap, and make the Lich itself fight (DD boss kit: summon, debuff, teleport).
- **Armored Lizard** (DH: 200 HP, 150 armor, 30 damage): little life, a huge damage-absorbing defence, an aura of cold;
  the map rule can be "exclusive frozen biome" with Monster_21 pale owlbears and fountains frozen until the Lizard
  dies, or required structures (heat braziers) that weaken its plating.
- **Lovecraftian sun-core** (not in DH): `AreaSpawnElementEnemyAction` (spawn around self with a chance and a cap) plus
  `TypeAdjacentCondition` (react to adjacent types) are the DH building blocks for tentacles that spawn on the map and
  convert nearby creatures into illuminated variants (Monster_22-26).
- **Red Dragon** (DH: 600 HP, 35 armor, 20 damage, "no quirks"): give it the highest HP pool, ranged fire (line or cone
  breath that leaves burning ground), Burn as its condition, and a lair map rule (more chests: a hoard guarded by
  imps; or eggs to destroy before it becomes vulnerable). It answers "no ranged attacks" in DH directly.

### 5.7 Where DH hard-wires the limits the designers disliked
**One skill per character**
- `Assets/Scripts/UI/HUD/PlayerSkillUI.cs:33`: `_skill = PlayerController.Element.GetComponent<PlayerSkill>()`, a
  single component, a single `_skillButton`, `_intervalText`, ready/interval containers (lines 10-13).
- `Assets/Scripts/UI/Tooltip/PlayerSkillTooltipTrigger.cs:18,28`: `GetComponent<PlayerSkill>()` again.
- `Assets/Scripts/Player/PlayerSkill.cs`: no slot, no unlock level, no cost (only `_interval`), no charges, no
  targeting (`ResolveSkill()` takes no target), `UseSkill()` neither checks readiness nor ends the turn.
- `Assets/Scripts/Player/PlayerSkills/HealingPlayerSkill.cs:7`: the only skill class, amount hard-coded (20).
- `Assets/Scripts/UI/LevelSelection/CharacterSelectionUI.cs:68-80`: the character panel shows no skill.
- `Assets/Scenes/Game.unity`: one HUD button wired to `PlayerSkillUI.UseSkill`; no input action for skills.

**No ranged attacks**
- `Assets/Scripts/Player/PlayerController.cs:43-59`: attacking is a blocked move into `CurrentPosition + direction`.
- `Assets/Scripts/Player/PlayerInput.cs:97-116` and `PlayerInputButton.cs`: input reduces to 4 unit directions; the
  mouse can only click the 4 neighbours.
- `Assets/Scripts/Map/MapElement.cs:93-121`: `InteractWithPosition` is a melee lunge (75 % of the way).
- `Assets/Scripts/Player/PlayerController.cs:80-85`: the target always hits back, so a ranged hit would be punished
  like a melee one.
- `Assets/Scripts/Map/MapElementDamage.cs:14-24`: `DealDamage(target)` has no range, line of sight or projectile.
- `Assets/Scripts/Enemy/AttackTypeAroundEnemyAction.cs`: `_range` scans a square but still lunges and trades blows;
  the only user (Ogre) uses range 1 behind an orthogonal-adjacency condition.
- No line-of-sight, projectile or area-targeting code exists anywhere in `Assets/Scripts`.

BE avoids all of these by taking DD's skill pipeline (targeting, areas, cooldowns, several skills per actor,
`dd_skills.md`) and DD's combat (attacks without automatic retaliation, ranged weapons and shots, `dd_combat.md`).

---

## 6. Open design questions
1. **Corruption budget**: how many turns per boss, and does it scale with world size, character difficulty or the
   Random option? DH used 300 for every boss on a 21 x 21 map.
2. **Stages**: keep DH's 6 stages? What happens at each (spawn waves, boss buffs, biome spread, warnings)? DH had no
   warnings at all.
3. **Boss location**: known from the start (DH minimap) or discovered (exploration, NPC hints, structures)?
4. **Boss behaviour**: DH bosses never move or attack first. Should BE bosses roam, hunt, or guard a lair?
5. **Win condition**: boss kill only, or a list (structures destroyed, then boss killed)? Do kills by conditions or
   summons count (DH: yes, through the goal)?
6. **Retaliation**: drop DH's automatic counter entirely, or keep it as a trait for specific monsters (the spiky
   Armored Lizard) or characters?
7. **Armored Lizard**: which mechanic replaces "150 flat armor" under DD's capped percentage armour?
8. **Lich waves**: size, cadence, where they appear, population cap, and whether undead hunt.
9. **XP economy**: DH gave 1 XP per kill, and its numbers suggest about level 6-8 by the boss (inferred). What level
   should a BE hero reach at the boss, and how much XP comes from chests and quests versus kills?
10. **Passives**: which DH artifact ideas (5.4) become which character's passives, and at which unlock levels?
11. **Obstacles**: destructible or not? Do abilities read adjacent trees and rocks (DH did)?
12. **Interactables**: do chests, fountains and NPCs occupy a cell and work by bumping (DH style), or are they
    stepped on / clicked (DD style)?
13. **Spawn layout**: DH's per-axis bands left obstacle-free "roads" along the axes. Should BE's world have roads or
    paths radiating from the centre on purpose?
14. **Free actions**: DH's skill was free. Should any BE ability or item use be free, or does everything cost a turn
    (DD rule)?
15. **Gold**: DH collected gold with no use. What does gold buy at traders, and what is the gold income per kill?
16. **Hover springs on the hero**: DH excludes the hero. Keep that?
17. **Random boss**: is the boss's identity hidden until found, and does Random change the turn budget or rewards?
