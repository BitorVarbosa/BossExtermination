class_name ColosseumRules
extends Resource
## The Colosseum's numbers and tables (DECISIONS CO2-CO11, CO23; ARCHITECTURE §22.3), data/colosseum/
## colosseum_rules.tres: the three tiers, the four arenas, the bout's dungeon type, the clean bonus, the bout pay and
## the purse dial. Content: shared and never changed at run time.

## The tiers in board order: Novice, Veteran, Champion.
@export var tiers: Array[BoutTierDef] = []
## The arenas in draw order (the day's stream picks among those not used yet, CO17).
@export var arenas: Array[ArenaDef] = []
## The bout's dungeon type (one floor; its stairs, exit, stash and hoard are never placed: ArenaBuilder builds the
## floor). RunSession reads its name, its floor count and its pile template.
@export var run_config: DungeonRunConfig
## The Pillar placed on an arena's column cells.
@export var pillar_template: EntityTemplate
## The closed gate's tiles, left, middle and right (each gate row of an arena is drawn with them).
@export var gate_textures: Array[Texture2D] = []
## The clean bonus in percent of the purse, rounded down (CO8).
@export var clean_percent: int = 25
## A fighter's bout pay in percent of its wage, rounded up (CO23).
@export var pay_percent: int = 50
## Scales every purse and clean bonus (CO11); 1 = the proposal's purses.
@export var purse_scale: float = 1.0


## The definition of [param tier] (an [enum Enums.BoutTier]), or null.
func tier_def(tier: int) -> BoutTierDef:
	for def: BoutTierDef in tiers:
		if def != null and int(def.tier) == tier:
			return def
	return null


## The purse a win of [param tier] pays: the tier's purse x [member purse_scale], rounded half up (0 for an unknown
## tier).
func purse_of(tier: int) -> int:
	var def := tier_def(tier)
	if def == null:
		return 0
	return maxi(0, floori(float(def.purse) * maxf(0.0, purse_scale) + 0.5))


## The clean bonus of [param tier]: [member clean_percent] of its purse, rounded down.
func clean_bonus_of(tier: int) -> int:
	@warning_ignore("integer_division")
	return purse_of(tier) * maxi(0, clean_percent) / 100


## What a win of [param tier] pays: its purse, plus the clean bonus when [param clean].
func prize(tier: int, clean: bool) -> int:
	return purse_of(tier) + (clean_bonus_of(tier) if clean else 0)


## Addition (milestone 22 step 6, DECISIONS LV24, LV25): the purse a win of [param card] pays: its own purse (the
## tier's grown with its difficulty, ×3 for a boss bout: BoutCard.purse) × [member purse_scale], rounded half up; the
## tier's ([method purse_of]) for a card without one (no level rules); 0 for no card.
func purse_for(card: BoutCard) -> int:
	if card == null:
		return 0
	if card.purse <= 0:
		return purse_of(card.tier)
	return maxi(0, floori(float(card.purse) * maxf(0.0, purse_scale) + 0.5))


## Addition (step 6): the clean bonus of [param card]: [member clean_percent] of [method purse_for], rounded down.
func clean_bonus_for(card: BoutCard) -> int:
	@warning_ignore("integer_division")
	return purse_for(card) * maxi(0, clean_percent) / 100


## Addition (step 6): what a win of [param card] pays: [method purse_for], plus [method clean_bonus_for] when
## [param clean].
func prize_for(card: BoutCard, clean: bool) -> int:
	return purse_for(card) + (clean_bonus_for(card) if clean else 0)


## The entry fee of [param tier] (0 for an unknown tier).
func fee_of(tier: int) -> int:
	var def := tier_def(tier)
	return maxi(0, def.fee) if def != null else 0
