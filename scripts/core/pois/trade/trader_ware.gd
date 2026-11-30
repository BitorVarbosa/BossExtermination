class_name TraderWare
extends RefCounted
## One gear slot of a trader's stock (GDD §13.6 "Stock"): what was rolled for it on the trader's `trade:<i>:<stage>`
## stream (the base type, the rarity, the highest item level of the trader's ring band, the price jitter and the
## seed its affixes roll from) and the item it shows now. Only the item level shown moves: it is
## min([member max_level], hero level + 2), re-evaluated each time the panel opens (TraderStock.refresh), and stats,
## value and price follow it; a bought item keeps the level it was bought at. Lifted from DD's MarketGood (BE phase
## B5). Run state, never saved.

## Its slot index on the trader's grid (0-5; slots below TraderDef.favored_slots are favored).
var slot: int = 0
## Its gear base type.
var base: ItemDef
## Its rarity (an Enums.Rarity value).
var rarity: int = Enums.Rarity.COMMON
## The highest item level it shows (drawn inside the trader's ring band).
var max_level: int = 1
## Its price jitter, a whole percent (90-110), fixed for the ware.
var jitter: int = 100
## The seed of its affix rolls: the item is rolled again from a fresh SeededRng(affix_seed) at each level, so the same
## ware always rolls the same affixes.
var affix_seed: int = 0
## True for a favored slot (the character's favored types).
var favored: bool = false
## True once bought (the slot stays empty until a restock).
var sold: bool = false
## The stage it was rolled at (0 = generation).
var stage: int = 0
## The item it shows (rolled at [member shown_level]); null before the first refresh.
var item: ItemDef
## The item level [member item] was rolled at (0 before the first refresh).
var shown_level: int = 0
## Its price at [member shown_level] (PriceBook.ware_price).
var price: int = 0


## The item level shown to a hero of [param hero_level]: min(max_level, hero level + 2), at least 1.
func level_for(hero_level: int) -> int:
	return maxi(1, mini(max_level, maxi(1, hero_level) + 2))
