class_name BossTheme
extends Definition
## A floor boss's theme (the user's request of 2026-11-14; DECISIONS BL3, BL4; ARCHITECTURE §46): the biome its lair's
## arena is laid in (the Unspeakable's burning hell, Ereshkigal's crystal halls among the stars, a dragon's basalt), the
## colour of its aura (its ki-like particles, its sprite's rim and its light) and the minions it may call mid-fight.
## Why: the user found a boss's minions and room unrelated to the boss ("minions that relate to the boss' design", "the
## tiles need to reflect the boss theme"), so a boss takes its look and its help from one record of its own kind or
## family. Content: data/levels/boss_theme_<key>.tres, listed in BossRules.themes; shared and never changed at run time.

## The lair's biome: every cell of a boss floor is drawn and lit with it (its floor, walls, stairs, exit and tint).
@export var biome: BiomeDef
## The aura's colour: the boss's rising particles, its sprite's rim glow and its light.
@export var aura_color: Color = Color(1.0, 0.32, 0.24)
## The summon the boss's kit offers in place of BossRules' generic one (null: a boss of this theme calls no help). A
## boss whose own kind already summons draws none from the kit (Bosses.kit_for).
@export var summon: SkillDef
## The kinds of this theme, first (the uniques and the exceptions to their family's theme).
@export var kinds: Array[EntityTemplate] = []
## The families of this theme (EntityKind.family), for the kinds no theme lists.
@export var families: PackedStringArray = PackedStringArray()


## True when [param kind] is listed by this theme ([member kinds]).
func lists(kind: EntityTemplate) -> bool:
	return kind != null and kinds.has(kind)


## True when [param kind]'s family is one of [member families].
func covers_family(kind: EntityTemplate) -> bool:
	if kind == null or kind.kind == null:
		return false
	return families.has(String(kind.kind.family))
