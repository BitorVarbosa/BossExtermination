## §7 Combat

Combat is DD's deterministic damage pipeline, ported almost verbatim: every attack is an ability cast (§8) that lands unless dodged, grows with attributes and damage factors, then shrinks through level gap, Guard, Armor and resistance before it commits. BE changes five things: bow shots are basic attacks, a death-ward stage serves Second Wind, three conditions and four passive families are new, brands and Thorns are generalised, and kills pay XP plus drop tables instead of DD's gold only.

### 7.1 Rules of engagement
- Every attack is an ability cast and costs 1 turn (§4). Bumping a creature or a structure is a basic attack; POIs are NEUTRAL props and cannot be attacked.
- Hits are one-sided: nothing strikes back except Thorns-family passives (§7.12). DH's mutual bump trade is dropped.
- No accuracy roll, block chance, parry or armor penetration. A hit lands unless the target dodges (§7.6) or a ward cancels it (§7.12).
- Damage is a float. Numbers show it rounded half up ("<1" for 0 < x < 0.5); bars use the float.
- Factions: the hero's offensive abilities affect MONSTER-faction combatants (creatures of every disposition, structures, bosses), never POIs and never the hero. Monster offensive skills affect only the hero; monsters never hurt each other (DD G16). Any hit on a non-hostile creature provokes it (§11).
- Determinism: crits draw from the `combat` stream, dodges from the `dodge` stream; nothing else in combat draws.

### 7.2 Damage pipeline
`DamageService` resolves requests from a FIFO queue. Reactions (Thorns, brands, Kindling) are appended and resolved in the same drain, at most 256 per drain. One request, in order:

| # | Stage | Rule |
|---|---|---|
| 1 | Outgoing amount | attacker-side formula (§7.3) |
| 2 | Crit | §7.5; direct hits only |
| 3 | Attacker damage factors | WILL_DEAL MODIFY hooks: monster level/rank factor, Champion ×1.25, Mighty ×1.5, of Slaying, legendaries; skipped for DoT ticks and reactions |
| 4 | Level gap | §7.7 |
| 5 | Wards | WILL_TAKE INTERCEPT: BossWardPassive cancels the hit ("WARDED") |
| 6 | Guard | WILL_TAKE MODIFY: flat cut per hit (§7.8); clamp ≥ 0 |
| 7 | Armor | physical direct hits only (§7.9) |
| 8 | Resistance | × (1 − r) (§7.10), r first capped by the attacker's `resist_cap` for that element [NEW, Kindling]; clamp ≥ 0 |
| 9 | Death ward [NEW] | damage that would empty the victim's HP while a DeathWardPassive is charged leaves 1 HP (§7.12) |
| 10 | Commit | HP − amount; `lost` = HP actually removed; number, popups, log (§7.15, §7.16) |
| 11 | Alert | the victim of a hero's hit notices the hero and a non-hostile creature becomes provoked; its group answers through §11's group alert (§20 Q45); a DoT tick alerts only an unaware victim; a cancelled hit alerts nobody |
| 12 | Victim observers | DID_TAKE: Thorns, Ember Skin, Frenzy |
| 13 | Attacker observers | DID_DEAL: Vampiric, brands, Kindling, on-hit conditions |
| 14 | Lethal check | HP ≤ 0 → kill flow (§7.13) or hero death (§7.14) |

Cut from DD: the feats note, codex mastery ×1.1, stealth sneak attacks and the Gold Fire Ward. Request flags kept: `is_basic`, `is_dot`, `is_push`, `true_damage` (no v1 source), `source_skill`, `source_condition`, `source_passive`.

### 7.3 Outgoing damage
| Hit | Formula | Notes |
|---|---|---|
| Weapon strike (basic attack, bow shots included) | (base + Attack) × (1 + Σ attribute × grade %) | grades S 6, A 5, B 4, C 3, D 2, E 1 % per point; Epic and Legendary weapons one letter better (§9) |
| Fists (empty hand, Magic Staff) | (3 + Attack) × (1 + STR × 4 %) | ungraded |
| Technique (martial ability) | weapon strike × technique_factor | strike of the right-hand weapon (bow shot included), else Fists; the ability's own base is ignored; never area-cut |
| Spell (INT ability) | (base + Spell Power) × (1 + INT × 5 %) | |
| Area spell | spell × 70 % per target | hero ability of band ≥ 1, not a technique, with an area (§8.1) |
| Heal (ability) | amount × (1 + WIL × 5 %) + % of Max HP | potions and food never scale; no v1 hero heal ability |
| Monster skill | skill base, × damage factors at stage 3 | no attributes, Attack 0 unless buffed; never area-cut |
| DoT tick (Burn, Poisoned) | flat × stacks × (1 + applier bonus) | hero applier: the applying ability's attribute, read at each tick (STR/DEX 4 %, INT 5 % a point); monster applier: its damage factor at application [BE] |
| Hazard tick | base × (1 + caster's attribute bonus) × caster's damage factors, fixed at cast | a DoT request; DD used the factors only |
| Aura tick | flat base, a DoT request from the host | AuraPassive (§7.12) |
| Push collision | 5 through the outgoing formula, physical | to the pushed and the struck combatant; never crits |
| Thorns reaction | flat amount, element-less | no crit, Armor or resistance; Guard applies |

DoT, hazard and aura ticks never crit and skip stage 3 and Armor; level gap, wards, Guard and resistance still apply. Spell Power adds only to INT damage effects (not DoT, hazards or heals). Weapon Attack and Spell Power by item level belong to §9.

### 7.4 Basic attacks
The basic attack is the right-hand weapon's strike; an empty hand or a Magic Staff strikes with Fists. Basic attacks cost no resource, have no cooldown and never sit on the hotbar.

| Weapon | Strike (DD id) | Base | Crit | Range | Scaling |
|---|---|---|---|---|---|
| none, Magic Staff | Fists `skill.fists` | 3 | 0 % | 1 | STR 4 %/point |
| Sword | Sword Strike `skill.swordbasic` | 6 | 5 % | 1 | STR B |
| Axe | Chop `skill.axebasic` | 7 | 5 % | 1 | STR B |
| Mace | Smash `skill.macebasic` | 8 | 0 % | 1 | STR B |
| Dagger | Stab `skill.daggerbasic` | 5 | 15 % | 1 | DEX A |
| Spear | Thrust `skill.spearbasic` | 6 | 10 % | 1 | STR C · DEX C |
| Short Bow | Shoot `skill.shoot` | 5 | 5 % | 5, LOS | DEX A |
| Long Bow | Long Shot `skill.shootlong` | 8 | 5 % | 6, LOS | DEX A |

- **Melee:** Chebyshev 1, no LOS needed (adjacent cells always see each other). A diagonal attack needs both orthogonal side cells walkable ("You can't reach around the corner.").
- **Bows [BE]:** the shot is the basic attack (`is_basic = true`, ENTITY, LOS). DD's content check "a basic attack is range 1" becomes "range ≥ 1, LOS when > 1".
  - Clicking a visible creature in range and in sight (§8.3) shoots; bumping an adjacent one shoots point-blank with no penalty. A shot needs only LOS; a diagonal bump obeys the corner rule like any bump (§4).
  - The arrow is a visual: it never hits a creature in its path. Trees, rocks and landmarks flagged `blocks_sight` (the Old Watchstone, §13.4) block the shot; bushes, water and every other POI do not (§4.9).
  - Shots trigger brands, Vampiric and Thorns exactly like melee basics (Thorns only when the archer stands adjacent).
  - A bow takes both hands (§9), so its wielder has no melee strike.
- **Staff:** a Magic Staff is a stat stick (§9); the Pyromancer's bump is Fists and Throw Flame is the real attack (§5).
- Monster basics use the same model: `lunge; dmg` in melee, `proj; dmg` at range (§11).

### 7.5 Crits
- Chance = skill crit + DEX × 1 % + Crit Chance stat, clamped to 0-100 %. Multiplier = 2.0 + Crit Damage (at least ×1).
- It is the same sum for every hit that can crit: basic attacks, techniques and spells alike (DD `CombatFormulas.crit_chance`). The skill crit is the cast ability's own (a technique uses its own, not its weapon strike's); DEX's +1 % a point always adds. Example: an L7 Warden's Charge (DEX 7) crits at 10 % + 7 % = 17 %, and at 15 % while Chilled ×2 lowers DEX to 5 (§15.9's scenario A).
- One draw per hit per target on `combat` (areas roll per target), before the hooks: a warded hit still consumes it.
- DoT, hazard and aura ticks, reactions and push collisions never crit.
- Monsters have DEX 0: they crit only through the skill's own chance (typically 5 %) unless a power adds Crit Chance.

### 7.6 Evasion
- Chance = Evasion (stat cap 50 %); one draw on `dodge` per target per cast, the first time an effect of the cast reaches it.
- Only single-target offensive steps can be dodged: basic attacks (bow shots included), bolts, single-target abilities. Areas (blasts, lines, cones, self-centred), DoT, hazards, auras and reactions cannot.
- A dodge removes the target from every effect of that cast (no damage, condition, push or pull); caster-side effects still happen (Charge still dashes). Popup "DODGED"; log "You dodge the Skeleton's Thrust." / "The Pixie Flask dodges your shot."; the victim is still alerted or provoked.
- v1 sources: light armor, cloaks, boots, bucklers and the Elusive affix (§9), Fleet-footed (§5); creatures per §11.

### 7.7 Level gap
Δ = |attacker level − victim level|. Up to 3 apart: ×1. Beyond: 10 % per extra level, capped at 40 %; the higher side's hits grow, the lower side's shrink. It applies to every request between leveled entities (DoT, hazards, auras and reactions included, attributed to their source).

| Hero | Foe | Hero's hits | Foe's hits |
|---|---|---|---|
| L5 | L6 | ×1.0 | ×1.0 |
| L5 | L10 | ×0.8 | ×1.2 |
| L10 | L15 boss | ×0.8 | ×1.2 |
| L8 | L15 boss | ×0.6 (cap) | ×1.4 (cap) |
| L15 | L9 | ×1.3 | ×0.7 |

A Standard hero meets the L15 boss at about L12-13 (§6) and fights at Δ2-3: no penalty; an Expert hero meets the L20 boss at about L19-20 (Δ0-1). Level badges show the gap tones (§6, §15).

### 7.8 Guard
- A flat cut on every hit after the level gap and before Armor: every element, DoT, hazards and reactions included. All sources add up; a hit cut to 0 shows "BLOCKED".
- Sources: Guarded (1 per stack); Stoneskin champions (GuardPassive, 1 + ⌊L/4⌋, §11.8); other GuardPassives (Glacius's Scaled Hide 3 + Hardened Scales, Frostward Aegis, creature bodies; §9, §11, §12).
- Tooltip: "Guard 6: every hit it takes is 6 lower." Counterplay: few big hits. DoT and small multi-hits are weak against Guard (Example 3).

### 7.9 Armor
- Cut = min(Armor × 5 %, 50 %) of a **physical** (Slashing) direct hit; 10 Armor reaches the cap. It never takes the last point (a hit ≥ 1 leaves ≥ 1).
- DoT, hazards, auras and reactions skip it; push collisions are physical and count.
- Sources: §9 (body armor by weight, shields, helmets, Guarding / of Protection), structures 2 (§12), creature bodies (§11), Glacius 10, 5 in its Shatterscale phase (§12). Tooltip: "Armor 3: physical hits −15 %."

### 7.10 Elements and resistances
Resistance r per element = Σ sources + resist-all, clamped to [−1, 1]; damage × (1 − r). r ≥ 1 → "IMMUNE" (no damage); 0 < r < 1 → "RESIST" tag; r < 0 is a weakness ("WEAK" tag). Element-less damage (Thorns) ignores resistance.

| Element | Shown as | Armor applies | Number colour | Brand verb | v1 damage | v1 resistance sources |
|---|---|---|---|---|---|---|
| Slashing | Physical | yes | (0.9, 0.9, 0.9) | cut | weapon strikes, bow shots, martial abilities, most creature basics, push collisions | Vulnerable −5 %/stack; creature bodies (§11) |
| Fire | Fire | no | (1, 0.5, 0.1) | burn | Pyromancer kit, Burn, Fire Imps, Red Wizards, Pyraxis | potion, affixes, Emberheart Staff (§9); Pyraxis 1 (0.5 against Kindling's cap; 0 in its Molten phase, §12), Glacius −0.3 |
| Cold | Cold | no | (0.5, 0.8, 1) | freeze | Glacius, Frost Owlbears, Freezing affix | potion, affixes, Frostward Aegis (§9); Glacius 1, Morvath 0.5, Pyraxis −0.3; Chilled −5 %/stack |
| Lightning | Lightning | no | (1, 0.92, 0.35) | shock | none in v1 (stat kept) | — |
| Poison | Poison | no | (0.45, 0.85, 0.3) | poison | Poisoned, spiders, rats, Venomous champions | affixes (§9); Morvath 1, undead (§11) |
| Shadow | Shadow | no | (0.55, 0.4, 0.8) | drain | Morvath, Zombies, Shadow Wraiths, the Gleaming One | affixes (§9); Morvath 1, the Gleaming One 0.5 |
| Holy | Holy | no | (1, 0.97, 0.78) | smite | Illuminated basics, Holy brand, Sunpiercer; the Gleaming One's Blinding Gaze, Radiant Tendrils' Radiant Lash, the Anchor Eyes' Searing Gaze aura (§12) | affix (§9); Illuminated +0.5, the Gleaming One 1, Morvath −0.5 |

Every source adds flat to the element's resistance stat (Resist conditions +5 % a stack).

### 7.11 Conditions
Rules (DD `ConditionsComponent`, kept unless marked):
1. **Stacks = intensity × duration.** Effects are per stack; a turn-decaying condition acts, then loses 1 stack at each host tick. Burn ×3 ticks 6, 4, 2 before scaling; N stacks of flat f total f × N(N+1)/2.
2. **Re-applying adds stacks** up to the cap. No refresh, no separate duration (Nourished is the one exception, below). The popup ("Burn ×3") shows on every application, even at the cap.
3. **The first applier stays the source** (kill credit, DoT scaling); later stacks join its instance.
4. **Timing:** monsters tick at the start of their turn, the hero at the end of the round (§4), so a condition always ticks once in the round it lands.
5. **Aura rule [NEW]:** stacks applied by an AuraPassive mark the instance fresh, so the host's next decay is skipped. Standing in an aura builds +1 stack a turn up to the cap; outside it, the condition decays as usual.
6. **Cleanse** (Potion of Curing, fountains) removes harmful conditions; death clears everything quietly.
7. **Monsters have no attributes**, so DEX/INT debuffs (Slowed, Chilled's DEX part) do nothing to them; Chilled's Cold weakness still works.
8. **Stun:** a monster holding Stunned when its turn starts skips its decision and its tick removes a stack, so Stunned ×1 = it loses its next turn. The hero is immune (DD "UNAFFECTED"); so are Boss-rank creatures and structures [BE].
9. **Warded bosses refuse harmful conditions** ("WARDED") while their gate holds [BE].

| Group | Condition (id) | Effect per stack | Max | Decay | Harmful | v1 sources |
|---|---|---|---|---|---|---|
| DoT | Burn `cond.burn` | 2 Fire a tick | 5 | −1/turn | yes | Fireball, Fire Storm, Kindling (+1 per Fire ability hit), Ember Skin, of Burning (§9), Pyraxis and Fire Imps (§11, §12) |
| DoT | Poisoned `cond.poisoned` | 2 Poison a tick | 8 | −1/turn | yes | Poison Arrow, of Venom (§9), Venomous champions, spider and rat bites (§11) |
| Debuff | Weakened `cond.weakened` | Attack −1 (skips its first decay) | 5 | −1/turn | yes | of Frost (§9), Marionette, Doom, the Cursed Graveyards' Grave Rot aura (§11, §12) |
| Debuff | Slowed `cond.slowed` | DEX −1 (no movement effect) | 5 | −1/turn | yes | Skull Spider, Marionette (§11) |
| Debuff | Vulnerable `cond.vulnerable` | Physical res −5 % | 10 | −1/turn | yes | Doom (§12) |
| Debuff | **Chilled** `cond.chilled` [NEW] | DEX −1 and Cold res −5 % | 5 | −1/turn | yes | Cold Presence and Frost Obelisk auras, Frost Breath, Glacial Grip ×3 (§12), Frost Owlbears (§11), the Frostward Aegis's Rime ×2 (§9) |
| Control | Stunned `cond.stunned` | the host skips its turn | 3 | −1/turn | yes | Shield Bash ×1 (§5); never the hero, Boss rank or structures |
| Buff | Might `cond.might` | Attack +1 | 10 | −1/turn | no | Potion of Might (§9), Dark Ascension (§12) |
| Buff | Agility `cond.agility` | DEX +1 | 10 | −1/turn | no | Disengage ×4 (§5), Potion of Agility (§9) |
| Buff | Enraged `cond.enraged` | Attack +4 | 1 | none | no | Frenzy (Frenzied champions, Pyraxis, Bloodlust Talisman), Ogre Brute rage |
| Buff | Guarded `cond.shield` | Guard 1 | 5 | −1/turn | no | Glaciate (Glacius, §12) |
| Buff | Stoneskin `cond.stoneskin` | Guard 2 | 1 | none | no | no v1 source: Stoneskin champions use a GuardPassive instead (§11.8) |
| Resist | Resist Fire / Resist Cold | Fire / Cold res +5 % | 10 | −1/turn | no | Potions of Fire / Cold Resistance (§9) |
| Heal | **Nourished** `cond.nourished` [NEW] | heals its pool evenly over the turns left | 5 | −1/turn | no | food (§9) |
| Marker | **Illuminated** `cond.illuminated` [NEW] | Attack +2, Holy res +0.5, gold tint and badge | 1 | none | no | Radiant Tendril conversion of kinds without Illuminated art (§12) |

**Nourished [NEW]** uses one new effect class, `HealPoolConditionEffect`. Eating sets stacks to 5 (turns left) and adds the food's heal (its % of Max HP at that moment, §9) to the instance's pool. Each hero tick heals pool ÷ stacks, then decays a stack, so the heal is spread evenly. Eating again adds the new heal to what remains and restarts the 5 turns. Damage does not interrupt it; overheal is lost; item heals never scale with WIL. Example: Raw Meat (15 %) at 95 Max HP heals 2.85 a turn for 5 turns; a second Raw Meat with 2 turns left gives (5.7 + 14.25) ÷ 5 = 3.99 a turn.

Chilled and Illuminated are data-only rows on existing effect classes (StatModifier, Resist, SpawnVisual). The other 21 DD conditions stay in the data library with no v1 source, as does Stoneskin; Taunted and Hidden are deleted with their party and stealth code.

### 7.12 Passive families
Passives are stateless `PassiveDef`s granted and revoked by token (DD `PassivesComponent`); one family per hook pattern. Tokens: character abilities −17000 − index (§8.6), gear per DD, champion powers from −14000, level factor −15000, boss powers from −16000, spaced 100 apart per source.

| Family | Exports | Trigger and effect | v1 users |
|---|---|---|---|
| Brand `BrandPassive` | element, amount, condition, stacks; NEW `trigger`, `element_filter` (shared with On-hit condition) | the host's own basic hit (melee or shot) that removed HP → a reaction hit of amount × (1 + the strike's attribute bonus) and/or stacks of the condition | Flaming, Freezing, Holy, of Burning, of Frost, of Venom, Emberheart Staff, Sunpiercer (§9) |
| Damage factor | percent | × percent on every hit the host deals (not DoT, not reactions) | monster level/rank factor, Champion ×1.25, Mighty ×1.5, of Slaying, Sunpiercer |
| Frenzy | condition, stacks | first hit leaving the host alive at ≤ 50 % HP → Enraged | Frenzied champions, Pyraxis, Bloodlust Talisman |
| Guard | amount | every incoming hit −amount | Glacius, Stoneskin champions (1 + ⌊L/4⌋, §11.8), Frostward Aegis, creature bodies |
| On-hit condition (generalised) | condition, stacks; NEW `trigger` (BASIC / ABILITY), `element_filter`, `resist_cap` | BASIC (DD): the host's basic hit that removed HP. ABILITY [NEW]: a direct hit of the host's own ability cast, of the filtered element, that removed HP (DoT and hazard ticks never trigger). Adds the stacks, scaled by the triggering ability's attribute. `resist_cap` (while granted): the host's damage of that element, DoT included, treats the victim's resistance above the cap as the cap | Venomous champions, creature bites (§11); **Kindling**: ABILITY, Fire → Burn ×1, `resist_cap` 0.5 (§5) |
| Resist | element (null = all), amount | flat on the resistance stat | gear (§9), creature and boss bodies |
| Thorns (generalised) | amount; NEW `condition`, `stacks`, `scaling` | an adjacent attacker's basic hit that removed HP → amount back (element-less) and/or stacks of the condition on the attacker | of Thorns, Thorny champions, Glacius (Thorny 2), Frostward Aegis (Rime: amount 3, Chilled ×2, §9.8); **Ember Skin**: amount 0, Burn ×2, scaling INT |
| Vampiric (extended) | amount; NEW `percent` | the host's basic hit that removed HP → heals amount + percent × HP removed (at least 1 in percent mode) | Vampiric affix, Vampiric champions, Fang of the Wild; **Bloodthirst**: percent 0.15 (§5) |
| **StatPassive** [NEW] | `grants: Array[StatGrant]` (stat, value, FLAT / PERCENT_ADD / PERCENT_MULT) | adds the modifiers under the grant token; revoke removes them | **Keen Eye**, **Fleet-footed** |
| **DeathWardPassive** [NEW] | `charges` 1, `recharge` FOUNTAIN / NEVER | stage 9: damage that would empty HP leaves 1 HP (nothing is removed at 1 HP or less) and spends a charge; for the rest of that round, further lethal damage also leaves 1 HP; popup "SECOND WIND". Several wards spend oldest first; drinking from a fountain recharges FOUNTAIN wards (§13) | **Second Wind**; Crown of Survival (§9) |
| **AuraPassive** [NEW] | radius, condition, stacks, every (1), damage, damage_element, damage_radius | at the host's turn start, every `every` rounds: each combatant hostile to the host within Chebyshev radius gets the stacks (aura rule, §7.11); those within damage_radius take the damage as a DoT request from the host | Glacius's Cold Presence (r3, Chilled ×1, 3 Cold within 1); structure auras, all r2: Frost Obelisks' Rime Field (Chilled ×1), Cursed Graveyards' Grave Rot (Weakened ×1), Anchor Eyes' Searing Gaze (6 Holy, no condition) (§12) |
| **BossWardPassive** [NEW] | gate (the boss's structure set) | WILL_TAKE INTERCEPT: while any gate structure stands, cancels every hit, DoT included, with "WARDED" and refuses harmful conditions; removed when the last structure falls (§12) | INVULNERABLE_UNTIL bosses (Glacius) |

Kept with no v1 user: Regen. Dropped: Gold Ward (its INTERCEPT pattern lives on in BossWardPassive). An AuraPassive ticks only while its host acts (the activity bubble, §4); structures carrying one are turn takers that never act (§12).

### 7.13 Kill flow
A creature at 0 HP dies at once, mid-round, after its observers ran (DD `DeathService.on_lethal`):
1. DEATH event; conditions cleared quietly; passives and hooks revoked; removed from the scheduler.
2. XP to the hero, whatever killed it (hit, DoT, hazard, Thorns): §6's kill XP × the modifiers below (the victim's, then the hunt XP rate, then Hunter's Gamble), multiplied in `Experience.grant` before the final rounding (§6). Log "The Owlbear dies. (+11 XP)", popup "+11 XP"; level-ups follow (§6, §8.7).
3. Credits: quest kill counters (§13), boss objectives (§12), the run tracker for the Run Summary (§3).
4. Drops: the creature's DropTable (format and gold formula §9, entries §11), rolled on the `drops` stream; gold × (1 + Gold Find).
5. Landing: one pile on the victim's cell, else the nearest free walkable cell (rings outward, row order), never on a POI; it merges with a pile already there.
6. Body: no corpse entity in v1 (no corpse abilities). The view leaves a remains decal that fades after 20 turns, or once 40 exist (§16.4).

| Victim | XP | Gold and drops |
|---|---|---|
| any creature | §6 formula: the kind's rank reward and the kill XP factor ×1.3 (a champion ×3, a layer on that rank, §6.10), −20 %/level beyond 5 below the hero, 0 from 10 below | its DropTable |
| summon (any summoner's) | ×0.5 | none; no quest credit |
| director spawn | ×0.5 | per §12 |
| Illuminated | ×1.5 | + Radiant Shard 50 % (§11) |
| structure | a Strong kill | rubble (§12) |
| boss | none (§6) | the hunt is won at once; reactions still queued are dropped (§3) |
| any, every hunt | the hunt XP rate: ×1.1 Standard, ×0.9625 Expert, after the rows above (§6) | gold unchanged |
| any, in a Hunter's Gamble run | ×1.1, applied last (§6) | gold ×1.1 (§3) |

Summons outlive their summoner (DD), except a boss's: they crumble when it dies ("The Raised Skeleton crumbles.", no XP; §12).

### 7.14 Hero death
- Damage that empties the hero's HP kills unless a death ward is charged (§7.12). No revive and no save (§3).
- DEATH event; the cause is recorded ("the Owlbear's Maul", "Burn from Pyraxis", "Glacius's Cold Presence"); log "You die: the Owlbear's Maul." (danger tone); the death recap keeps the killing blow and the last 3 hits ("Maul 7 · Burn 4 · Cold Presence 3").
- The round stops at once (§4) and the run ends as DIED. A boss that died earlier in the same round already won the hunt (ties go to the hunter, §3).
- Presentation: darken, Defeat screen, Run Summary (§16, §15, §3).

### 7.15 Combat log
DD `CombatText` wording, minus floors and party names. "You" for the hero, "the " + name for creatures, bosses by name. One merged line per cast (up to 3 targets named). Tones: combat, danger (damage to you, harmful conditions on you, your death), loot, info, progress. Lines about hosts in the fog are hidden (DD G15).

| Event | Line |
|---|---|
| Basic hit / crit | "You hit the Owlbear for 24." / "You crit the Owlbear for 48!"; shots read "You shoot the Zombie for 29." |
| Ability | "Your Fireball hits the Rat King for 35, the Giant Rat for 69 (critical) and 3 others." |
| Monster attack | "The Owlbear's Maul hits you for 7." |
| Dodge | "You dodge the Skeleton's Thrust." / "The Pixie Flask dodges your shot." |
| DoT | "The Rat King takes 14 Fire damage (Burn)." |
| Guard / ward | "Your Long Shot hits Glacius for 27. Its guard absorbs 7." / "The Frost Obelisks shield Glacius (2 left)." (once per cast) |
| Resist / immune / stun | "Pyraxis resists: 4 damage." / "Morvath is immune to Poison." / "Glacius is unaffected." |
| Reactions | "Thorns: you take 2." / "The Ogre Brute catches fire (Burn ×2)." / "Bloodthirst heals you 4." |
| Second Wind | "Second Wind! You cling to life." |
| Conditions | "The Zombie is burning (Burn ×3)." / "You are no longer chilled." |

Kill, crumble and death lines are in §7.13 and §7.14.

### 7.16 Feedback hooks (values: §16)
The core records VisualEvents and the view replays them; the simulation never waits (§4).
- Per committed hit: NUMBER (committed amount, overkill included, element colour, crit flag) → tag popups (RESIST, GUARD −N, WEAK) → SHAKE (attacker-to-victim direction) → FLASH.
- Word popups: DODGED, IMMUNE, BLOCKED, WARDED (boss colour), UNAFFECTED, SECOND WIND; "Burn ×3"-style condition popups.
- Carriers: LUNGE (melee) and PROJECTILE (shots, bolts) hold the hit's events until impact; CAST and IMPACT frame abilities; TELEPORT and MOVE tagged `dash`, `leap` or `pushed` show movement.
- Kill: DEATH, "+N XP", LEVEL_UP, SPAWN of the loot pile. HP, MANA and CONDITIONS events come from the components.
- Hit-stop and trauma classes: hit, crit, kill, hero hit, boss hit, hero death, boss death.

### 7.17 Threat preview
DD `RunQueries` threat queries, adapted:
- **Enemy tooltip and Inspect:** "Can hit you for 6-14 next turn" (min-max through every stage of §7.2, against your current Guard, Armor and resistances), plus one line per attack with readiness (format §8.9).
- **Danger map (F, §4):** cells each visible provoked hostile can hit next turn (basic or ready skill), plus aura rings, hazard cells with their damage per turn, and telegraphed cells (§8.9). In-view rows carry DD's threat chips (ATK 5 · SHOT 6 · AREA 9).
- **Wait and rest:** the HP bar's "−N if you wait" stripe and the rest estimate use the same queries; when the total would be lethal, the stripe turns red and says whether Second Wind is ready.
- **No threat** from unprovoked Passive, Timid and Skittish creatures or dormant bosses ("Passive: won't attack unless provoked").
- **While aiming:** per-target predictions with KILL / KILL? / IMMUNE / BLOCKED / WARDED chips (§8.5).

### 7.18 Worked examples
Inputs not owned here are marked with their owner. Monster HP and hits use DD's level budget (`ReferenceHero`, `Levels`) with shape 1.0; §11 holds each kind's real shape.

**Example 1: L5 Warden vs an L6 Owlbear (Standard rank, Passive).**
- Warden: auto-allocated (§6 focus 2 : 1 : 2 gives +3 STR, +2 DEX, +3 VIT) → STR 10, DEX 7, VIT 11. Kit: Sword (item level 1, Attack 3), Round Shield (Armor 1, +4 HP), Scale Mail (Armor 2, +8 HP).
- Attack = 4 (hero block, §6) + 4 (Warden) + 3 = 11. Max HP = 30 + 10 + 33 + 10 (growth) + 12 = 95. Armor 3 (−15 %). Crit 5 % + 7 % = 12 %.
- Sword Strike = (6 + 11) × (1 + 10 × 4 %) = 23.8; crit 47.6.
- Owlbear (Standard): HP = hit(6) 29.4 × k(6) 2.02 = 59.4; Maul = the L6 standard hit, 8.2. Δ1: no level gap.
- §5: Shield Bash = strike ×1.0 + Stunned ×1 (2 Energy, cooldown 2); Bloodthirst heals 15 % of the HP a basic hit removes.

| Round | Warden | Owlbear |
|---|---|---|
| 1 | bump: Sword Strike 23.8 → 35.6 left; the Owlbear is provoked; Bloodthirst gains nothing (full HP) | Maul 8.2 × 0.85 = 7.0 → Warden 88.0 |
| 2 | Shield Bash: 23.8 → 11.8; Stunned ×1 | skips its turn |
| 3 | Sword Strike: dies (the number shows 24; 11.8 HP removed); Bloodthirst +1.8 → 89.8 | — |

Rewards: +11 XP (kill XP round(1.3 × 6 × 1.06⁵) = round(10.4) = 10, × the hunt XP rate 1.1 = 11; Expert's ×0.9625 gives 9.6, so 10), 9 gold on its 60 % roll, Raw Meat per §11. A 12 % crit on round 1 ends it a round sooner. The same fight against an **L10** Owlbear (Δ5, orange badge): 118 HP, the Warden hits for 19.0 (×0.8) and needs 7 hits, and each Maul lands for 10.8 (×1.2).

**Example 2: L12 Pyromancer, Fireball into a Rat King pack.**
- Pyromancer: auto INT 3 : WIL 1 (+17 INT, +5 WIL) plus the kit's INT +3 → INT 28, WIL 11, DEX 5. Spell Power 15 (on-level Uncommon staff, round((2 + 12) × 1.05), the §5 benchmark convention).
- §5: Fireball 8 Fire, 3×3, 5 Mana, cooldown 2, crit 10 %, Burn ×2; Throw Flame 6 Fire, 3 Mana; Kindling adds Burn ×1 per Fire ability hit.
- Per target: (8 + 15) × (1 + 28 × 5 %) × 70 % = **38.6** (crit 15 %: 77.3). Burn ×3 (2 + Kindling) ticks 2 × 3 × 2.4 = 14.4, then 9.6, then 4.8.
- Pack: Rat King L11 (Standard, 126 HP) and the 4 Giant Rats it summoned (Minion, L11, 50 HP each). Δ1: no level gap. A Standard hunt: XP × 1.1.

| Round | Pyromancer | Pack |
|---|---|---|
| 1 | Fireball on the King: 5 hits of 38.6 → King 87.4, rats 11.4; Burn ×3 on all | each rat's turn-start Burn (14.4) kills it before it acts (+2 XP each: Minion 4 × 0.5 summon × 1.1 = 2.2); King 73.0, Burn ×2 left |
| 2 | Throw Flame on the King: (6 + 15) × 2.4 = 50.4 → 22.6; Kindling → Burn ×3 | King ticks 14.4 → 8.2, Burn ×2 left |
| 3 | no Mana needed: step back or Wait | King ticks 9.6 and dies (+15 XP: 14 × 1.1 = 15.4) |

Total: 8 Mana, 3 turns, 23 XP. Without Kindling the rats' first tick (9.6) would leave them at 1.8, and kills by DoT pay XP like any other.

**Example 3: L13 Ranger vs Glacius at stage 5 (a Standard hunt's usual boss level and time, §6; §12.11's model hero).**
- Ranger: auto STR 1 : DEX 3 : VIT 1 (+14 DEX) plus the bow's DEX +1 → DEX 23. On-level Uncommon Long Bow: Attack round((2 + 13) × 1.05) = 16 (§5 convention). Attack = 4 + 16 = 20. Keen Eye (L7): Crit +5 %, Crit Damage +0.25.
- Long Shot = (8 + 20) × (1 + 23 × 5 %) = **60.2**; crit chance 5 + 23 + 5 = 33 %, ×2.25. §5: Aimed Shot ×1.4 with +30 % crit; Poison Arrow ×0.8 + Poisoned ×4.
- Glacius L15 (§12): HP 161.2 × 6 (Boss) × 0.5 = 484; Armor 10 (50 %), 5 (25 %) once Shatterscale starts at ≤ 50 % HP; Guard 3 + Hardened Scales 4 at stage 5 = 7 (Glaciate's Guarded adds up to 5 more); Thorny 2; Cold res 1, Fire −0.3. Δ2: no level gap.

| Attack | Raw | − Guard 7 | × Armor 50 % | Lands |
|---|---|---|---|---|
| anything while a Frost Obelisk stands | — | — | — | WARDED (0); Poisoned refused |
| Long Shot | 60.2 | 53.2 | 26.6 | 27 |
| Long Shot, crit | 135.5 | 128.5 | 64.2 | 64 |
| Aimed Shot | 84.3 | 77.3 | 38.6 | 39 |
| Aimed Shot, crit (58 %) | 189.6 | 182.6 | 91.3 | 91 |
| Poison Arrow | 48.2 | 41.2 | 20.6 | 21 |
| Poisoned ×4 ticks (DEX 23 → ×1.92) | 15.4 / 11.5 / 7.7 / 3.8 | 8.4 / 4.5 / 0.7 / 0 | none (DoT) | 8 / 5 / 1 / BLOCKED |

- Expected damage: Long Shot 39.0, Aimed Shot 69.2, so about 49 a turn with Aimed Shot on every cooldown, and 74 once Shatterscale halves the Armor: about 8 shooting turns for 484 HP. §12.11's model adds Glaciate, 65 % uptime and adds: about 15 rounds. Guard turns Poison Arrow's 38 poison into 14.
- From 4+ cells (5+ once Shatterscale widens Cold Presence to r4) the Ranger stays outside Cold Presence and never triggers Thorny (adjacent basic hits only). At stage 1 (Guard 3) a Long Shot lands for 28.6, so waiting costs about 7 % per arrow; a Pyromancer's Fire skips Armor and takes ×1.3.

### Built from
- DD: `scripts/core/combat/damage_service.gd`, `damage_request.gd`, `damage_context.gd`, `combat_formulas.gd`, `death_service.gd`, `combat_text.gd`, `passives_component.gd`, `passives/*.gd`; `scripts/core/conditions/conditions_component.gd`, `condition_instance.gd`, `effects/*.gd`; `scripts/core/levels/levels.gd`, `monster_levels.gd`, `reference_hero.gd`; `scripts/core/skills/effects/hazard_effect.gd`, `scripts/core/levels/hazards.gd`; `scripts/core/util/hook_registry.gd`; `scripts/core/run/run_queries.gd` (preview, threat); `scripts/core/visual/visual_event.gd`; data `data/config/combat_rules.tres`, `data/levels/levels_rules.tres`, `data/conditions/*.tres` via `tools/content/tables/conditions.tsv`.
- DH: `Assets/Scripts/Artifacts/ArtifactBehaviour/DeathProtectionArtifact.cs` (Crown of Survival → Second Wind). DH's flat-armor bump trade is not ported.

### Decisions made here
- Structures are immune to Stunned, like the hero and the Boss rank (the latter decided with §5); champions (a layer on the kind's rank, §6.10) and Strong creatures are not.
- Monster-applied DoT scales with the monster's damage factor at application (DD: ×1 at every level). Aura ticks stay flat (Cold Presence's 3 is the sheet's number).
- A hero's hazard ticks scale with the cast's attribute, with no Spell Power and no area cut (DD: caster damage factors only); this matches §5's Flame Wall.
- The death ward is a new pipeline stage just before commit. The rest-of-round floor at 1 HP follows §5; several wards spend oldest first.
- Aura rule: aura-applied stacks skip the host's next decay, so Chilled builds +1 a turn inside Cold Presence instead of hovering at 1.
- Warded bosses also refuse harmful conditions.
- Crit chance is one sum for every hit that can crit (§7.5): the ability's own crit + DEX × 1 % + Crit Chance, so techniques and spells gain DEX's crit like basic attacks (DD `CombatFormulas.crit_chance`); tooltips show the total.
- Family homes for the v1 passives, as §5 chose: Kindling is the On-hit condition family with an ABILITY trigger, an element filter and `resist_cap`; Ember Skin is Thorns with a condition and INT scaling; Bloodthirst is Vampiric's new `percent`. The resistance cap reads the attributed attacker, so DoT ticks honour it too.
- Summons pay ×0.5 XP (per the sheet) but no gold, no drops and no quest credit. They outlive a regular summoner; a boss's summons crumble.
- No corpse entities: a view decal fades after 20 turns, or once 40 exist (§16.4). Drops land on the victim's cell or the nearest free walkable cell, never on a POI.
- Food heals over a few turns, with no hunger [USER]: Nourished spreads its pool evenly over the turns left and is not interrupted by damage.
- New "WEAK" tag for negative resistance. XP modifiers multiply before the final rounding, in §7.13's order: the victim's, then §6's hunt XP rate (×1.1 Standard, ×0.9625 Expert), then Hunter's Gamble. Grant tokens are spaced 100 apart per source.
- Dropped: Gold Ward, codex/feats/stealth stages, 22 unused DD conditions (data kept; `cond.stoneskin` is one, because Stoneskin champions use §11.8's level-scaled GuardPassive), Taunted and Hidden (deleted).

### Open questions
1. **Monster DoT scaling** (§20 Q8): should monster Burn and Poison scale with the monster's level (this draft), or stay DD-flat (2 a stack at any level, nearly harmless past L8)?
2. **Herd alerts** (§20 Q45, owned by §11): stage 11 provokes the creature hit. Should its group-mates within 8 cells join in (§11's draft), or stay calm?
