class_name ChampionMaker
extends RefCounted
## BE phase B3 (GDD §10.10 step 4, §11.8): the champion layer of one island build, as the WorldBuilder's creature step
## calls it (WorldBuildRequest.champion_maker = [code]ChampionMaker.new(rules).make[/code]): it remembers the names
## the island's champions took, so no family name repeats on the island, and promotes each leader that won its ring's
## champion roll with its ring's power count (ChampionRules.be_power_count) through Champions.promote, on the stream it
## is handed (the `spawn` stream). Run state of one build only.

## The champion rules (GameConfig.champions).
var rules: ChampionRules
## The names the island's champions took so far (name -> true).
var used_names: Dictionary = {}


## Proposed: a maker for one island under [param champion_rules].
func _init(champion_rules: ChampionRules = null) -> void:
	rules = champion_rules


## Promotes [param leader] (a creature of ring [param ring] that won its champion roll) on [param rng]: its ring's
## powers, a fresh family name, the layer. Returns its title ("" without rules: nothing changes and nothing is drawn).
func make(leader: Entity, ring: int, rng: SeededRng) -> String:
	if rules == null or leader == null:
		return ""
	return Champions.promote(leader, rng, rules, rules.be_power_count(ring), used_names)


## Promotes [param target] as a SLAY_CHAMPION quest target (GDD §11.8, §13: ChampionRules.be_slay_powers powers) on
## [param rng]; B5 calls it with the quest's own stream. The name may instead come from the quest (B5 then sets
## ChampionRoom.title).
func make_slay(target: Entity, rng: SeededRng) -> String:
	if rules == null or target == null:
		return ""
	return Champions.promote(target, rng, rules, rules.be_slay_powers, used_names)
