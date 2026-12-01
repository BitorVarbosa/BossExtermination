## §6 Attributes, Stats & Progression

BE keeps DD's five attributes, its stat engine and its modifier model, with one stat renamed (Armor) and one dropped (Sneak Damage). Progression is a run-scale XP curve with a cap of 15 (Expert 20), fed by kills, chests, quests, regions, clue sites and structures, and scaled by a hunt XP rate (×1.1 Standard, ×0.9625 Expert, 6.6) so the hero meets the boss at L12-13 (Expert L19-20). Each level gives 2 attribute points, which DD's `PointAllocator` spends at once by the character's focus unless the player turns auto off. Monsters level by ring through DD's budget formulas, ranks and level gap. This section owns all of those numbers; character values are in §5 and the damage pipeline is in §7.

### 6.1 Attributes

| Attribute | id | Each point gives | Stats tab shows |
|---|---|---|---|
| **Strength** | `stat.str` | +4 % damage to STR-scaled abilities and ungraded STR hits (a graded weapon uses its letter grade, §7, §9); **+1 Max HP** | "18 · +72 % · +18 HP" |
| **Dexterity** | `stat.dex` | +4 % damage to DEX-scaled abilities and ungraded DEX hits; **+1 % crit chance** on every attack and spell | "26 · +104 % · crit +26 %" |
| **Intelligence** | `stat.int` | **+5 %** spell damage, including the spell's Burn and other damage-over-time; **+1 Max Mana** | "32 · +160 % spells · +32 MP" |
| **Willpower** | `stat.wil` | **+5 %** healing done by abilities (potions and food never scale); **+0.25 Mana Regen** | "13 · +65 % heals · +3.25 regen" |
| **Vitality** | `stat.vit` | **+3 Max HP** | "19 · +57 HP" |

- **Value sources.** Starting values come from the `CharacterDef` (§5). Both they and allocated points are **base** values; gear and conditions are **modifiers**. The minimum is 0 and there is no maximum.
- **Derivations** (DD `data/config/combat_rules.tres`). Each derived stat holds one FLAT modifier equal to the attribute's **final** value × the per-point amount, so gear and buffs on an attribute also move its derived stats:

  | Attribute | Derived stat | Per point |
  |---|---|---|
  | Strength | Max HP | 1 |
  | Vitality | Max HP | 3 |
  | Intelligence | Max Mana | 1 |
  | Willpower | Mana Regen | 0.25 |

- **Scaling** (DD AT6):
  - a basic attack scales with its weapon's attribute (bare hands: STR);
  - a technique deals the weapon strike × its factor;
  - other damaging abilities scale with INT, and heals with WIL;
  - a damage-over-time remembers its applier's attribute and reads it again at every tick.
- **Monsters have no attributes.** Their stats come from the level budget (6.10).

### 6.2 Stats

**Hero base block** (DD `statblock.player`, unchanged): all five attributes 5, Max HP 30, Max Mana 10, Mana Regen 1.25, Health Regen 0, Attack 4.

| Stat | id | Hero base | Range / cap | Display | Fed by |
|---|---|---|---|---|---|
| Max Health | `stat.maxhp` | 30 | ≥ 1 | "152" | STR ×1, VIT ×3, growth, armor and jewelry, Sturdy / of Vigour, conditions |
| Max Mana | `stat.maxmana` | 10 | ≥ 0 | "Mana 63" or "Energy 22" (§5) | INT ×1, growth, staves, robes, hats, Arcane / of Wisdom |
| Mana Regen | `stat.mana_regen` | 1.25 (+3 for Energy characters) | ≥ 0 | "5.5 / 10 turns" | WIL ×0.25, `CharacterDef`, robes, of Clarity |
| Health Regen | `stat.hp_regen` | **0** | ≥ 0 | "—" at 0 | Regenerating affix (Rare+), the Regenerating condition |
| Attack | `stat.attack` | 4 | no minimum (Weakened can make it negative) | "11" | `CharacterDef` (Warden +4), weapons, shields, Sharp / Mighty / Keen, Might +1 per stack, Weakened −1 per stack |
| Spell Power | `stat.spell_power` | 0 | ≥ 0 | "3" | Magic Staff (every rarity), robes and hats (from Uncommon), Mystic |
| **Armor** | `stat.armor` (DD `stat.armour`) | 0 | ≥ 0; each point cuts 5 % of a physical hit, max 50 % (10 points) | "3 (15 %)" | armor, shields, helmets, Guarding / of Protection |
| Evasion | `stat.evasion` | 0 | 0-50 % | "12 %" | light armor, cloaks, bucklers, boots, Elusive, Fleet-footed |
| Crit Chance | `stat.crit` | 0 | the total is clamped to 0-100 % | the basic attack's total, "14 %" | DEX ×1 %, the ability's own crit, of Precision, Keen Eye |
| Crit Damage | `stat.crit_damage` | 0 | multiplier = ×2 + stat (at least ×1) | "×2.25" | Deadly, axes, Keen Eye |
| Gold Find | `stat.gold_find` | 0 | ≥ 0 | "10 %" | of Greed |
| Resistances (7) | Slashing ("Phys"), Fire, Cold, Lightning, Poison, Shadow, Holy | 0 | sum plus "resist all", clamped to −100 … +100 % | RESISTS line "Phys 0 · Fire 20 % · Cold 0 · …" | affixes, potions (Resist ×8 = 40 %), Legendaries, Chilled (−5 % Cold per stack) |
| Guard (a derived row, not a stat) | — | 0 | — | "Guard 2" | Guarded and other guard conditions and passives: a flat cut on every hit, every element, damage-over-time included (§7) |

- **Dropped:** Sneak Damage (no stealth).
- **Stats tab layout** (DD `scripts/ui/windows/stats_tab.gd`):
  - attributes;
  - DERIVED, left column: Max HP, Max Mana (shown as Mana or Energy), Mana Regen, Health Regen, Armor, Evasion, Guard;
  - DERIVED, right column: Attack, Spell Power, Basic hit, Crit Chance, Crit Damage, Gold Find;
  - the RESISTS line;
  - ACTIVE conditions.
- **Tooltips** split each value by source: "7 Warden + 11 allocated = 18" and "30 base + 35 from levels + 57 from Vitality + 18 from Strength + 12 from gear = 152".

### 6.3 Modifier model

**Fold** (DD `scripts/core/util/stat.gd`, Kryzarel model, which DH also used):
- `final = (base + Σ FLAT) × (1 + Σ PERCENT_ADD) × Π (1 + PERCENT_MULT)`.
- The result is rounded half-to-even to 4 decimals, then clamped to the stat's range.
- Type order: FLAT 100, PERCENT_ADD 200, PERCENT_MULT 300.
- Values stay floats end to end; the UI rounds them.

| Writer | Kind | Examples |
|---|---|---|
| `CharacterDef` attributes and stats | base | Warden STR 7, Attack +4; Energy's Mana Regen +3 |
| Allocated points | base | +1 per point (6.8) |
| Growth | base | `hp_per_level` × (L − 1), `mp_per_level` × (L − 1) |
| Monster level budget | base (Max HP) | 6.10 |
| Equipment `StatGrant`s | any type; the source is the worn item | Scale Mail: Max HP +8, Armor +2 |
| Derivations | FLAT; the source is the rule | STR → Max HP |
| Conditions | any type × stacks, restacked in one batch | Might +1 Attack per stack; Chilled −1 DEX and −5 % Cold resistance per stack |
| Passives (new `StatPassive`) | FLAT or percent; the source is the grant token | Keen Eye, Fleet-footed |
| Champion, Illuminated | PERCENT_ADD on Max HP, with a token | Champion +100 % (6.10); Illuminated +30 % (§11) |

### 6.4 Resources

- **Two pools.** One is Health (`stat.maxhp`). The other is the ability pool (`stat.maxmana`), named by `CharacterDef.resource_name`: **Mana** for the Pyromancer, **Energy** for the Warden and the Ranger. It is one stat with one set of affixes; the **Mana/Energy Tonic** restores 30 % of it (§9).
- **Max-change rule** (DD G10, `scripts/core/combat/bounded_value.gd`):
  - when a maximum rises, the current value rises by the same amount;
  - when it falls, the current value is clamped, and a living hero keeps at least 1 HP;
  - levels never refill.
- **Regeneration** (DD `scripts/core/turns/turn_system.gd` `_regenerate`). Each of the hero's own turns adds regen ÷ 10 to a store; whole points are gained and the fraction carries over.
  - Base Health Regen is **0**. HP comes back only from potions (30 / 50 %), the Restoration Draught (25 %, §9.9), food (Nourished: 8-25 % over 5 turns, §9), fountains (100 %, §13), Bloodthirst, the Bloodlust Talisman (5 % per kill, §9.8), Health Regen gear, and resting beside the campfire (below).
  - **Resting** (§4.6) restores the pool, plus HP with Health Regen gear or Nourished. **Beside the campfire** (within Chebyshev 2 of the Hunter's Camp campfire, §13.9) HP also regenerates while resting: **+2 % Max HP per round**, rest rounds only (a plain Wait there heals nothing), added to the HP store with any Health Regen. Every round of rest burns 1 corruption turn.

| Character | Pool L1 | Regen L1 | Empty → full by rest, L1 | Pool L15 | Regen L15 | Empty → full, L15 |
|---|---|---|---|---|---|---|
| Warden | 15 Energy | 5.5 | 28 turns | 22 | 5.5 | 40 turns |
| Ranger | 15 Energy | 5.5 | 28 turns | 22 | 5.5 | 40 turns |
| Pyromancer | 28 Mana | 3.25 | 87 turns | 63 | 5.0 | 126 turns |

### 6.5 Levels and the XP curve

`xp_for_next(L) = round_half_even(50 × 1.07^(L−1))` (DD `scripts/core/defs/level_curve.gd` with `base_xp` 50 instead of 1,000).
- The cap is **L15 on a Standard Hunt (1,127 XP)** and **L20 on an Expert Hunt (1,869 XP)**.
- At the cap the XP bar reads "MAX LEVEL" and further XP is dropped. Kill lines show only the XP that counts, after the hunt XP rate (6.6; DD `Experience.added_for`).
- Several level-ups from one grant are processed in a loop, and surplus XP carries over.

| L | XP to next | Total to reach | L | XP to next | Total to reach |
|---|---|---|---|---|---|
| 1 | 50 | 0 | 11 | 98 | 691 |
| 2 | 54 | 50 | 12 | 105 | 789 |
| 3 | 57 | 104 | 13 | 113 | 894 |
| 4 | 61 | 161 | 14 | 120 | 1,007 |
| 5 | 66 | 222 | **15** | 129 (Expert) | **1,127** (Standard cap) |
| 6 | 70 | 288 | 16 | 138 | 1,256 |
| 7 | 75 | 358 | 17 | 148 | 1,394 |
| 8 | 80 | 433 | 18 | 158 | 1,542 |
| 9 | 86 | 513 | 19 | 169 | 1,700 |
| 10 | 92 | 599 | **20** | — | **1,869** (Expert cap) |

**Pace.** Kill XP grows 6 % a level and the curve 7 %, so a level always costs about 6-7 on-level standard kills of base XP (6.4 at L1, 7.2 at L14; kill XP includes the kill XP factor, 6.6). At the hunt XP rate (6.6) that is about **6-7 kills on Standard** (5.8 at L1, 6.6 at L14) and **7-8 on Expert** (6.7 at L1, 7.9 at L19). Chests, quests and other sources shorten that (6.11).

### 6.6 XP sources

**Unit.** K(L) = `round(6 × 1.06^(L−1))`, DD's XP of an on-level Standard kill at level L (DD `Levels.kill_xp`), before BE's kill XP factor. Chests, quests, regions and clue sites are whole multiples of K, so tooltips can say "6 × K"; a creature kill pays 1.3 × it (the kill XP factor, below).

| Source | Formula | Notes |
|---|---|---|
| **Kill** | `round(1.3 × 6 × 1.06^(L−1) × rank_reward)`, at least 1 [USER, 2026-12-01 balance pass] | L is the victim's level; rank_reward is in 6.10; 1.3 is the **kill XP factor** (`LevelRules.kill_xp_factor`), applied inside the rounding to creature kills and to boss structures (a Strong kill), never to K's sources. Every creature death counts, whatever killed it (a hit, Burn, Flame Wall, Thorns), because monsters never kill each other (§11). |
| Champion | 3 × the kind's kill XP | DD `Champions.xp_of` |
| Falloff on kills | −20 % per level beyond 5 below the hero; 0 from 10 below | 6 below → 80 %, 7 → 60 %, 8 → 40 %, 9 → 20 %, 10+ → 0. Example: an L13 hero kills an L5 standard for 4 base XP (9.85 × 40 % = 3.9; 4 after the Standard hunt XP rate, 4.4). Quest kill credit ignores falloff (§13). |
| Summons, director spawns | ×0.5 | Summons also take the Minion rank. A `BossDef` may override (§12). Includes Giant Rats, Morvath's skeletons and the Lich waves. |
| Illuminated creature | kill XP at its new level (+1) × 1.5 | §11 |
| **Chest** | `round(1.5 × K(low))` | low = the lowest level of the ring band; the Hunter's Camp counts as R1 |
| **Big chest / hoard chest** | 3 × the chest | includes the Dragon's Hoard (§12) |
| **Quest** | 6 × K(Lq) | Lq = the middle of the giver's ring band, rounded down: 3 / 7 / 11, Expert 3 / 7 / 12 / 17 (§13) |
| Region discovery | K(low) | first entry only; R0, the start region, gives none (§3) |
| Clue site inspection | K(low) | §13 |
| Boss structure | a Strong kill at the structure's level | §12 sets the level |
| Boss | none | the run ends at once (§3) |
| **Hunt XP rate** | ×1.1 on a Standard Hunt, ×0.9625 on an Expert Hunt (provisional until M3b's Expert sweep) [USER, 2026-12-01 balance pass] | every gain from every source, after the source's own formula and before the Hunter's Gamble |
| Hunter's Gamble (Random boss, §3) | ×1.1 | applied last, after the hunt XP rate |

- **`Experience.grant` order (binding).** Every XP gain goes through it in this order:
  1. **base:** the source's formula from this table, with its own factors (rank reward, the kill XP factor and falloff inside the kill XP, champion ×3, ×0.5 for summons and director spawns, ×1.5 for Illuminated creatures);
  2. **hunt XP rate:** ×1.1 Standard, ×0.9625 Expert;
  3. **Hunter's Gamble:** ×1.1 on a Random hunt;
  4. **rounding:** the product is rounded half-to-even once, as DD rounds its run multiplier (`Num.round_to_int`).

  In code, steps 2 and 3 are DD's run multiplier (`Experience.multiplier`, set once at run creation): 1.1 (1.21 with the Gamble) on Standard, 0.9625 (1.05875) on Expert. Examples: an R2 Standard kill (11) gives 12 on a Standard hunt (12.1) and 13 with the Gamble (13.31); an L7 quest (54) gives 59 (59.4); an R3 chest (15) gives 16 (16.5, half-to-even); an Expert R4 Standard kill (20) gives 19 (19.25).
- Kills fall off; no other source does.
- Kill lines, their "+N XP" popups and chest lines show the XP after all four steps.

**Worked values per ring** (low · mid · high level of the band):

| Source | R1 (L1-5) | R2 (L5-9) | R3 (L9-13) | Expert R4 (L15-19) |
|---|---|---|---|---|
| K, the unit (not a kill) | 6 · 7 · 8 | 8 · 9 · 10 | 10 · 11 · 12 | 14 · 15 · 17 |
| Kill, Minion | 2 · 3 · 3 | 3 · 3 · 4 | 4 · 4 · 5 | 5 · 6 · 7 |
| Kill, Standard | 8 · 9 · 10 | 10 · 11 · 12 | 12 · 14 · 16 | 18 · 20 · 22 |
| Kill, Strong | 16 · 18 · 20 | 20 · 22 · 25 | 25 · 28 · 31 | 35 · 40 · 45 |
| Champion of a Standard kind | 24 · 27 · 30 | 30 · 33 · 36 | 36 · 42 · 48 | 54 · 60 · 66 |
| Champion of a Strong kind | 48 · 54 · 60 | 60 · 66 · 75 | 75 · 84 · 93 | 105 · 120 · 135 |
| Director undead (Standard, ×0.5) | 4 · 4 · 5 | 5 · 6 · 6 | 6 · 7 · 8 | 9 · 10 · 11 |
| Chest / big chest | 9 / 27 | 12 / 36 | 15 / 45 | 21 / 63 |
| Quest | 42 (L3) | 54 (L7) | 66 (L11) | 90 (L17) |
| Region / clue site | 6 | 8 | 10 | 14 |
| Boss structure | — | — | 31 (L13) | 45 (L19) |

Expert's R2 (L5-10) and R3 (L10-15) use the same formulas. Expert R3, for example, gives chest 15, big chest 45, quest 66 (L12) and region 10.

Every value in this table is base XP (the ×0.5 row is shown rounded; a grant multiplies it unrounded). A grant multiplies it by 1.1 on Standard or 0.9625 on Expert and rounds once: an R1 chest's 9 gives 10 on Standard (9.9) and 9 on Expert (8.66).

### 6.7 Level-up rewards

1. **+2 attribute points.** Auto-allocation spends them at once (6.8); otherwise they are banked.
2. **Growth.** + `hp_per_level` Max HP and + `mp_per_level` to the pool: Warden 2.5 / 0.5, Ranger 1.5 / 0.5, Pyromancer 0.5 / 1. Current HP and pool rise by the same amount (no refill). Points put into STR, VIT or INT heal their own increase the same way.
3. **New abilities** whose unlock level is reached (§5 tables). Learning, the toast and hotbar placement are in §8.
4. **Feedback** (DD UI_DESIGN 4.22 plus DH's number pops; timings in §16):
   - the XP bar fills and flashes, "Level 4!" rises over the hero, and the sidebar level flashes;
   - log line "You reach level 4. (Vitality +1, Strength +1)" (the points in the order they were spent, DD `points_text`), then any "You learned Charge!" line;
   - with auto off: toast "Level 4! 2 attribute points to spend (C)" and a "+2" badge on the Stats button.

   No modal; the game never stops.

### 6.8 Attribute points: auto-allocation, manual mode, respec

**State per run:** `auto_allocate` (ON by default), `focus` (from the `CharacterDef`), `allocated {STR, DEX, INT, WIL, VIT}`, `unspent`.

**Algorithm.** DD `scripts/core/party/point_allocator.gd`, `next_attribute`, ported verbatim and generalised from `CompanionRecord` to a points dictionary:

```text
total       = sum of the focus's positive shares
spent_after = 1 + sum(allocated)
for attr in [main] + [STR, DEX, INT, WIL, VIT]:      # main = largest share; ties in STR, DEX, INT, WIL, VIT order
    deficit = max(0, share(attr)) * spent_after - allocated[attr] * total
    keep the first attr with a strictly larger deficit
```

- It is deterministic and uses integer math.
- It reads **only allocated points**: base, gear and buff values are ignored.
- An attribute with share 0 never receives a point.

| Character | Focus (`FocusBuildDef`) | Main | First points |
|---|---|---|---|
| Warden | Bulwark, STR 2 : DEX 1 : VIT 2 | STR | STR VIT · DEX STR · VIT STR · VIT DEX · STR VIT · (repeat) |
| Ranger | Sharpshooter, STR 1 : DEX 3 : VIT 1 | DEX | DEX STR · DEX VIT · DEX DEX · STR DEX · VIT DEX · (repeat) |
| Pyromancer | Inferno, INT 3 : WIL 1 | INT | INT INT · WIL INT · (repeat) |

At L15 the allocated points are Warden STR +11, DEX +6, VIT +11; Ranger STR +6, DEX +17, VIT +5; Pyromancer INT +21, WIL +7 (totals in §5.6).

**Auto ON (default).** On level-up, `unspent += 2`; then, while `unspent > 0`, the next attribute from the algorithm gets one point. The log shows "(Strength +1, Vitality +1)", as DD's `MemberBuilder.points_text` does, and the Stats-tab rows tick up.

**UI.** The Stats tab (Character window, key C) shows:
- a toggle "Auto-assign points";
- the focus line "Focus: Bulwark · STR 2 : DEX 1 : VIT 2";
- a preview "Next level: STR, VIT" (the algorithm run two points ahead);
- a tooltip: "Each level's 2 points follow your focus. Turning auto back on first feeds the attributes that fell behind."

Character Selection shows the same toggle, ON by default for every run (there is no profile in v1).

**Auto OFF (manual mode, DD's Stats tab unchanged):**
- points accumulate as "N points to spend";
- [−] / [+] per attribute (or ← / →) builds a pending plan, shown as "(+1)" with "» new" previews on every derived value;
- **Apply** is all-or-nothing, and **Reset** clears the plan;
- refusals: "Points can't be taken back: drink a Respec Potion." and "Choose at least one point to spend.".

Toggling, allocating, Apply and Reset are **free** (no turn).

**Turning auto back on** spends every unspent point at once, with **catch-up**: the allocator sees only allocated points, so attributes the player starved get the next points until the ratio is restored. It never moves points already spent.

*Worked example.* A Warden reaches L5 in manual mode with DEX +6 spent and 2 points unspent. Turning auto on gives point 7 to STR (deficits STR 14, DEX −23, VIT 14; the tie goes to the main attribute) and point 8 to VIT, for STR +1, DEX +6, VIT +1. Every later point goes to STR or VIT; DEX's next point would be the 33rd. At L15 the build is STR +11, DEX +6, VIT +11, exactly the pure Bulwark build.

**Respec Potion** (traders only, 60 g, §9 / §13). Drinking it costs **1 turn** and refunds every allocated point.
- **Auto ON:** the points are re-spent at once by the focus (DD `PointAllocator.respend`), so the build snaps back to the pure focus build.
- **Auto OFF:** they all become unspent.
- Refusals are free. "Nothing to refund." when no point is allocated. "Your points already follow your focus." when auto is ON and the allocation already equals the focus build.

Abilities are level-based and never change on a respec.

### 6.9 Item requirements

- **Level only.** An item can be equipped when **item level ≤ hero level + 2**. There are no attribute requirements, so auto-allocation can never lock a character out of its own drops.
- Tooltips show "Requires level 9" (for an item level 11), in red when unmet. An equip attempt that fails is refused for free: "Requires level 9: you are level 7.".
- Items of item level 3 or less show no requirement. Consumables have none.
- Item level is the level of the item's source (§9). Worn items stay usable forever, because levels never drop.

### 6.10 Monster levels, ranks and the level budget

**Ring bands.**

| Ring | Standard | Expert |
|---|---|---|
| R0 Heartland (Passive creatures only) | 1-2 | 1-2 |
| R1 | 1-5 | 1-5 |
| R2 | 5-9 | 5-10 |
| R3 | 9-13 | 10-15 |
| R4 | — | 15-19 |
| Boss | 15 | 20 |

**Spawn level.** Levels rise with distance, WoW-style; the placement itself is §10.10.
1. Take t = (d − ring inner) / (ring outer − ring inner), where d is the cell's distance from the centre.
2. Level = round(lerp(band low, band high, t)) + a jitter of −1, 0 or +1.
3. Clamp to the band and to the kind's own level range (DD `FloorBands.overlap`).

In R2, for example, d 23 gives level 5, d 28 gives 7 and d 33 gives 9.

Exceptions:
- summons take the summoner's level;
- fixed guardians and SLAY champions take the ring band's top (§10.10);
- director spawns follow §12;
- Illuminated creatures gain +1 level (§11);
- structures follow §12.

**Level gap** (DD `Levels.gap_percent`, unchanged). Every hit gains or loses 10 % per level beyond 3 levels apart, capped at 40 %, in both directions. An L11 hero against the L15 boss deals −10 % and takes +10 %; at L9 it is −30 % and +30 %.

**Level badge** (DD `scripts/ui/framework/level_badge.gd`). "Lv 7" is coloured by the gap (the creature's level minus the hero's):

| Gap | Tone | Colour |
|---|---|---|
| ≤ −10 | TRIVIAL (no XP) | grey |
| −9 … −4 | EASY | green |
| −3 … +3 | EVEN | yellow |
| +4 … +6 | HARD | orange |
| +7 … +10 | DEADLY | red |
| > +10 | "Lv ??" | with a skull |

**Ranks** (DD `data/levels/levels_rules.tres` arrays, retuned for BE):

| Rank | HP × | Damage × | XP & gold × | Shown | Used for |
|---|---|---|---|---|---|
| Minion | 0.4 | 0.7 | 0.3 | — | summons and small critters (§11) |
| Standard | 1 | 1 | 1 | — | most kinds |
| Strong | 2 | 1.2 | 2 | "Strong" | brutes, mimics, guardians, boss structures |
| **Boss (BE)** | 6 × the boss's health multiplier | 2.0 | 20 (unused: the boss's death ends the run) | "Boss" | the hunted boss (§12) |

- **Champion is not a rank: it is a layer on the kind's rank, as in DD.** It serves roaming champions and SLAY_CHAMPION targets (§10, §11, §13), shown as "Champion · VAMPIRIC · THORNY". On top of the kind's rank it multiplies HP ×2, damage ×1.25 and XP ×3 (gold and drops per §9), so a Standard champion is HP ×2, damage ×1.25 and XP ×3, and a Strong champion is HP ×4, damage ×1.5 and XP ×6.
  - HP: a PERCENT_ADD of +100 % on Max HP.
  - Damage: a ×1.25 `DamageFactorPassive` (§7).
  - XP: DD `Champions.xp_of`.
- **DD's Elite rank** (6 / 3 / 5) is unused, and **DD's Boss row** (15 / 3.2 / 20, tuned for a party of four) is replaced.

**Budget formulas** (DD `scripts/core/levels/reference_hero.gd`, `levels.gd`, unchanged). The **reference hero** of level L has 2L points, half in STR and a third in VIT, and Uncommon gear of its level:
- STR = 5 + L and VIT = 5 + 2L/3;
- hit(L) = (8 + 4 + (2 + L) × 1.05) × (1 + 0.04 × STR);
- HP(L) = 30 + STR + 3 × VIT + (22 + 4.4L) × 1.05.

Two curves set the budget:
- k(L), the hits a standard monster takes: 0.8 at L1, rising to 3 at L10, flat after;
- t(L), the hits the reference hero takes: 15 at L1, falling to 13 at L20.

From them:
- **Monster Max HP** = round(hit(L) × k(L) × rank HP × shape), at least 1. Shape = the kind's block HP ÷ its tier's average (§11).
- **Damage factor** = HP(L) ÷ t(L) × rank damage ÷ the tier's average hit. It is granted as a `DamageFactorPassive`, so a kind that hits like its tier average deals exactly the "standard hit".

| L | Standard HP / hit | Minion | Strong | Champion (Standard kind) | Boss (×1.0) | Kill XP Mi / St / Sg / Ch |
|---|---|---|---|---|---|---|
| 1 | 15 / 5.4 | 6 / 3.8 | 30 / 6.5 | 30 / 6.7 | 90 / 10.8 | 2 / 8 / 16 / 24 |
| 3 | 29 / 6.5 | 12 / 4.5 | 59 / 7.8 | 59 / 8.1 | 176 / 13.0 | 3 / 9 / 18 / 27 |
| 5 | 48 / 7.6 | 19 / 5.3 | 96 / 9.2 | 96 / 9.5 | 289 / 15.3 | 3 / 10 / 20 / 30 |
| 7 | 72 / 8.8 | 29 / 6.2 | 144 / 10.6 | 144 / 11.0 | 432 / 17.6 | 3 / 11 / 22 / 33 |
| 9 | 101 / 10.0 | 40 / 7.0 | 202 / 12.0 | 202 / 12.5 | 607 / 20.0 | 4 / 12 / 25 / 36 |
| 11 | 126 / 11.3 | 50 / 7.9 | 252 / 13.5 | 252 / 14.1 | 757 / 22.5 | 4 / 14 / 28 / 42 |
| 13 | 143 / 12.5 | 57 / 8.8 | 286 / 15.0 | 286 / 15.7 | 859 / 25.1 | 5 / 16 / 31 / 48 |
| **15** | 161 / 13.9 | 64 / 9.7 | 322 / 16.6 | 322 / 17.3 | **967 / 27.7** | 5 / 18 / 35 / 54 |
| 17 | 180 / 15.2 | 72 / 10.7 | 360 / 18.3 | 360 / 19.0 | 1,081 / 30.4 | 6 / 20 / 40 / 60 |
| 19 | 200 / 16.6 | 80 / 11.6 | 400 / 20.0 | 400 / 20.8 | 1,201 / 33.3 | 7 / 22 / 45 / 66 |
| **20** | 211 / 17.4 | 84 / 12.1 | 421 / 20.8 | 421 / 21.7 | **1,264 / 34.7** | 7 / 24 / 47 / 72 |

The Kill XP column includes the kill XP factor ×1.3 (6.6). A Strong champion doubles the Champion column's HP and hit: at L13 it has 572 HP, hits for 18.8 and gives 93 XP (3 × the Strong kill's 31).

**Boss HP** with the §12 health multipliers:

| Boss | L15 (Standard) | L20 (Expert) |
|---|---|---|
| Morvath (×1.0) | 967 | 1,264 |
| Glacius (×0.5) | 484 | 632 |
| Pyraxis (×1.33) | 1,286 | 1,681 |
| The Gleaming One (×1.0) | 967 | 1,264 |

An on-level hero kills a standard monster in 2.3-2.9 hits from L8 on and survives 8-20 standard hits (§5.6). The L15 boss kills an L13 Warden in about 9 hits (an L15 one in about 10) and the Pyromancer in about 4 (§5.6).

### 6.11 XP economy check

**Standard supply at generation** (base XP, before the hunt XP rate). The counts are §10's (§10.7, §10.10); the rank mix is an estimate. The table is Morvath's hunt; the other bosses follow as changes.
- Average kill XP, with the kill XP factor (6.6): R1 5.9 (some Minion critters), R2 9.5 (Strong kinds + 4 % champions), R3 14.0 (Strong kinds + 8 % champions). §19.4's Minion-heavy tables give less without the factor: the M3a balance pass measured R1 4.5 and R3 10.8 a kill, and the factor ×1.3 brings them to these averages (measured: R0-R1's creatures 122 base XP, R3 14.1 a kill) [USER, 2026-12-01 balance pass].
- Fixed Strong creatures: 6 shrine guardians and 2 big-chest guards at the ring band's top, and 3 mimics at its middle (they are depth-biased). R2 holds 3 guardians, 1 guard and 1 mimic (75 + 25 + 22 = 122 XP); R3 holds 3 guardians, 1 guard and 2 mimics (93 + 31 + 56 = 180 XP).
- Structure guards (2 per structure, at the ring band's top) are the boss's own kinds (§12), so their rank and XP differ by boss:

  | Boss | Guards | XP each | 6 guards |
  |---|---|---|---|
  | Morvath | a Skeleton Spearman and a Zombie per graveyard: Standard, L13 | 16 | **96** |
  | Glacius | 2 Frost Owlbears per obelisk: Strong, L13 | 31 | **186** |
  | The Gleaming One | 2 Illuminated Troglodyte Miners per Anchor Eye: Standard, L14, XP ×1.5 | 26 (17 × 1.5 = 25.5, half-to-even) | **156** |
  | Pyraxis | none (no structures) | — | **0** |

| Source | R0-R1 | R2 | R3 | Total |
|---|---|---|---|---|
| Roaming creatures (2 + 20 / 34 / 56) | 122 | 323 | 784 | 1,229 |
| Fixed creatures: the Strong ones + Morvath's structure guards | — | 122 | 276 | 398 |
| Chests, shrine chests included (6 / 11 / 13) | 54 | 132 | 195 | 381 |
| Big chests (R2 1, R3 1) | — | 36 | 45 | 81 |
| Quests (camp + R1 ×2 / R2 ×2 / R3 ×1) | 126 | 108 | 66 | 300 |
| Regions and clue sites (3 + 1 / 4 + 1 / 4 + 1) | 24 | 40 | 50 | 114 |
| Boss structures (3) | — | — | 93 | 93 |
| **Total (Morvath)** | **326** | **761** | **1,509** | **≈ 2,600** |

**Supply against demand at the hunt XP rate.** At ×1.1, Morvath's ≈ 2,600 base XP (2,596) is worth ≈ 2,860 earned.
- **L13 (894 XP, 813 base) needs about 31 % of the supply; L15 (1,127 XP, 1,025 base) about 39 %.** The typical winning route below collects about a third of it by the lair.
- Per-boss changes against the table (base XP):
  - Glacius: Strong guards, +90 (≈ 2,690; ≈ 2,950 earned);
  - the Gleaming One: +60 for its guards (≈ 2,660; ≈ 2,920 earned), and Illuminated kills at ×1.5;
  - Pyraxis: chests ×1.5 (+150) and 3 hoard chests (+135), but no structures (−93) and no guards (−96): about +100 net (≈ 2,690; ≈ 2,960 earned);
  - Morvath: its undead waves (×0.5) come on top.
- The Hunter's Gamble (×1.1 after the rate, ×1.21 in all) brings each level about 10 % sooner.

**Expert supply.** §10's counts give about 260 roaming creatures (R4 129), 40 chests, 4 big chests, 9 quests, 16 regions, 4 clue sites, 9 shrines, 5 mimics, and 4 structures with 8 guards (Morvath's Standard guards, as above: 168 XP; Glacius's Strong Frost Owlbears give 340). Average kill XP, with the kill XP factor, is R2 10.2, R3 15.6 and R4 22.3 (to re-measure, M3a balance pass: the pass measured Standard only). That totals **≈ 7,200 base XP, ≈ 6,900 earned at ×0.9625**, and **L20 (1,869 XP, 1,942 base) needs about 27 % of it**. In both modes the binding limit is turns, not supply.

**Expected level by turn** (typical winning route, at the hunt XP rate). The route earns about 0.84 XP a turn in R1, 1.0 in R2 and 1.16 in R3 on Standard, and 0.735 / 0.875 / 1.12 / 1.4 in R1-R4 on Expert, after the rate: the pace that meets §3's targets. At ×1.1 (Expert ×0.9625) that is about 0.76 / 0.91 / 1.05 base XP a turn on Standard and 0.76 / 0.91 / 1.16 / 1.45 on Expert. The pre-balance model credited R1 with 1.05 base XP a turn (§3's early hunt: the Elder's quest and 1-2 more, 15-20 kills, 4-6 chests); which beats make up the lower base rates is to re-measure (M3a balance pass). The balance pass's hunt bot reached L4 at turn 260 and L8 at 560 (`docs/build/status/e1_balance.md`); DD's sweep bot (§18) must confirm the rates.

| Standard | Turn 0 | 150 | ≈ 260 | 450 | ≈ 560 | 700 | 800 | 850-950 | ≈ 1,085 |
|---|---|---|---|---|---|---|---|---|---|
| Where | Hunter's Camp | R1 | R1 → R2 | R2 | R2 → R3 | R3 | R3, structures and lair | boss fight | a thorough hunt only |
| Level | 1 | 3 | 5 | 7 | 9 | 10 | 12 | **12-13** | 15 (cap) |

- **The hero meets the boss at L12-13** (L12 ≈ turn 795, L13 ≈ 885, L14 ≈ 980). The level gap to the L15 boss is then 2-3, inside the free 3 levels (6.10), so it carries no penalty.
- **Cross-check by activity (to re-measure, M3a balance pass).** By the lair the route earns about 920-1,040 XP: L13, and L14 only at the very top. At ×1.1 that is about 840-950 base XP. The pre-balance activity list (about 60 kills, Strong guardians included, ≈ 660; 4 quests ≈ 200; about 12 chests ≈ 145; 9 regions and 3 clue sites ≈ 100; 3 structures 93) now adds up to about 1,200 base XP before Morvath's undead, which at ×1.1 would pass the L15 cap, so a typical winning route collects less than that list by the lair; the balance pass's bot met the level targets with fewer chests and quests. The activity behind the targets, and the undead's share, are re-measured by the sweep.
- A direct hunt against a boss without required structures (Morvath's are optional; Pyraxis has none) reaches the lair around turn 800 at L11-12; at L11 the 4-level gap costs 10 % each way (6.10). Each further level up to L13 costs about 85-90 turns of R3 hunting (1.16 XP a turn after the rate).
- **The cap needs thorough play.** L15 comes about turn 1,085 on this pace, after the usual boss fight, and needs about 39 % of the island's supply. Waiting for it costs about 150-200 turns: the time-versus-power choice of pillar 2.

| Expert | Turn ≈ 260 | 600 | 1,050 | 1,300 | ≈ 1,550 | ≈ 1,700 | boss fight |
|---|---|---|---|---|---|---|---|
| Where | R1 → R2 | R2 → R3 | R3 → R4 | R4 | R4 | R4, the lair | the lair |
| Level | 4 | 8 | 13 | 16 | 19 | **20 (cap)** | **19-20** |

The Expert cap arrives about turn 1,700 (≈ 1,675 on this pace), so the hero meets the boss at L19-20; reaching L20 well before the lair takes a thorough, XP-dense route. With the Hunter's Gamble the Standard hero meets the boss at L13-14 (the cap about turn 1,000) and the Expert cap comes about turn 1,550.

### Built from

- **DD stat engine:** `scripts/core/util/stat.gd`, `stat_modifier.gd`, `scripts/core/combat/stats_component.gd`, `bounded_value.gd`; `data/stats/*.tres`; `data/config/combat_rules.tres`.
- **DD progression:** `scripts/core/defs/level_curve.gd`, `scripts/core/progression/experience.gd` (`multiplier`, the run multiplier that carries the hunt XP rate and the Gamble; `gain_for`), `skill_points.gd`; `scripts/core/party/point_allocator.gd`, `focus_build_def.gd`, `member_builder.gd`; `scripts/ui/windows/stats_tab.gd`, `scripts/ui/tooltips/stat_tooltips.gd`.
- **DD monster levels:** `scripts/core/levels/levels.gd`, `reference_hero.gd`, `monster_levels.gd`, `level_rules.gd`; `scripts/core/champions/champions.gd` (`xp_of`); `data/levels/levels_rules.tres`; `scripts/ui/framework/level_badge.gd`.
- **DD regeneration and tooling:** `scripts/core/turns/turn_system.gd` (regen); `tools/content/sweep_bot.gd` (the auto-spend loop and pacing sweeps).
- **DH:** `Assets/Scripts/Map/MapElementLevel.cs` is contrast only (10 kills a level, ×5 stats; not ported).

### Decisions made here

1. **Hero block.** It keeps DD's **Attack 4**; the sheet lists only HP, Mana and regen. The id `stat.armour` becomes `stat.armor`, and `stat.int` displays as "Intelligence".
2. **Weapon letter grades stay as in DD.** The sword is STR B at 4 % per point and the bow DEX A at 5 % per point; the 4 % in 6.1 applies to ungraded hits.
3. **XP unit.**
   - The integer Standard kill XP K, without the kill XP factor (decision 13), is the unit for chests (1.5 K), big chests (3 × chest), quests (6 K at the band middle, rounded down, matching §13), regions and clue sites (K at the band low).
   - The Hunter's Camp counts as R1, and R0 gives no region XP.
   - Only kills fall off.
   - XP past the cap is lost (as in DD).
4. **Multipliers.** Summons give ×0.5 XP (DD gives 0, G28), following the sheet's "summons and director spawns: 50 %". All XP multipliers are applied in `Experience.grant` in one fixed order (base with its source factors → hunt XP rate → Hunter's Gamble) and rounded half-to-even once. Every creature death credits XP, whatever killed it.
5. **R0 creatures** are level 1-2.
6. **Champion** is DD's layer on the kind's rank (×2 HP, ×1.25 damage, ×3 XP), matching §7, §10, §11 and §13. It is not a rank: the Ranks table (6.10) has no Champion row, and the layer is described under it.
7. **Respec** gains a refusal, "Your points already follow your focus.", and re-spends at once when auto is on. The Character Selection toggle is ON for every run.
8. **The XP supply check (6.11) is Morvath's hunt.** Structure guards are the boss's own kinds (§12), and only Glacius's are Strong, so 6.11 lists each boss's guard XP and supply change against Morvath's table.
9. **Hunt XP rate** (decided; it was §20 Q1). Every XP gain is multiplied by **1.1 on a Standard Hunt and 0.9625 on an Expert Hunt** [USER, 2026-12-01 balance pass], in `Experience.grant` after the base formula and before the Hunter's Gamble (×1.1); rounding stays half-to-even, once. Ruling R1 set 0.8 and 0.7; the M3a balance pass measured the level curve still 2 levels short at turn 560 and raised the Standard rate, the first lever §3 names for level misses, and Expert's in the same 0.875 ratio, provisional until M3b's Expert sweep (§20, decision 10). The sheet's formulas stay as they are, except the kill XP factor (decision 13). Targets: Standard L5 about turn 260, L9 about 560 and L12-13 at the boss (about turn 850-950); Expert L19-20 at the boss, with the cap about turn 1,700. Only the Standard cap (L15) needs thorough play; an Expert hero usually caps before the boss.
10. **Route XP rates (6.11).** The route earns about 0.84 XP a turn in R1, 1.0 in R2 and 1.16 in R3 after the rate (Expert 0.735 / 0.875 / 1.12 / 1.4), the pace of §3's targets: about 0.76 / 0.91 / 1.05 base XP a turn at ×1.1. The pre-balance model's 1.05 / 1.25 / 1.45 base XP a turn (R1 from §3's early-hunt beats over about 260 turns) assumed ×0.8; which beats make up the new base rates is to re-measure, and the sweep bot confirms them.
11. **Resting beside the campfire** heals +2 % Max HP per rest round within Chebyshev 2 (§4.6, §13.9); a plain Wait there heals nothing.
12. **The Warden's Bulwark order is a 5-level cycle** (STR VIT · DEX STR · VIT STR · VIT DEX · STR VIT, as §5.6), so level 7 has STR +5, DEX +2, VIT +5 (STR 12, DEX 7, VIT 13, Max HP 108: §15.9's scenario A) and level 8 adds DEX, STR. Log lines name the points in the order they were spent (DD `points_text`).
13. **Kill XP factor ×1.3** [USER, 2026-12-01 balance pass]. A creature kill pays round(1.3 × 6 × 1.06^(L−1) × rank_reward) (`LevelRules.kill_xp_factor`, inside the rounding; champions ×3, summons and director spawns ×0.5 on top), and a boss structure, a Strong kill, pays it too. K, the unit of chests, quests, regions and clue sites, keeps DD's formula. 6.11's per-kill averages (R1 5.9, R3 14.0) assumed fewer Minions and more Strong kinds than §19.4's spawn tables give (the M3a balance pass measured 4.5 and 10.8); the factor restores 6.11's supply on kills alone (§20, decision 10).

### Open questions

1. **Expert ability depth (§20 Q44, needed by M2: the Skills tab).** Every kit is complete at L12 (§8.7), so Expert levels 13-20 give only attribute points and growth (6.7). Should Expert add ability ranks after L12 (for example +20 % effect or −1 cooldown at L15 and L18, numbers in §5), or are attributes and loot the only deeper build?
