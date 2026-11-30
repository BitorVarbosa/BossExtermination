class_name StatDerivation
extends Resource
## One stat that raises another (DECISIONS AT4; ARCHITECTURE §36.3): each point of [member source]'s final value adds
## [member per_point] to [member target] (Strength to Max Health 1, Vitality to Max Health 3, Intellect to Max Mana 2,
## Willpower to Mana Regen 0.25). The list lives in GameRules.derivations, so the balance step moves the numbers in
## data; StatsComponent keeps one modifier per derivation on the target, refreshed whenever the source changes, so gear,
## races, conditions and allocated points that move an attribute move its derived stats too. A helper record inside
## GameRules, so it has no id of its own.

## The stat whose final value is read (an attribute).
@export var source: StatDef
## The stat the derivation adds to.
@export var target: StatDef
## What one point of the source adds to the target.
@export var per_point: float = 0.0
