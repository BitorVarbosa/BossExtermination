class_name TraderDef
extends Definition
## A trader's names, stock rules and prices (GDD §13.6, §18.6 "TraderDef"): 6 names with their possessives, 6 gear
## wares (2 favored), the supply rows, markup and jitter, sell rates, the rumor and the restock. Content:
## data/traders/trader_<id>.tres (id [code]trader.<id>[/code]). Created by BE phase B0 as data only; the POIs module
## (B5) owns it (TraderStock and TradeSession use it).

## The six names, drawn without repeats per island (Marta, Bertil, Lisbet, Anselm, Hedda, Jory); a trader's name is
## the first draw on its `trade:<i>:0` stream.
@export var names: PackedStringArray = PackedStringArray()
## Each name's possessive, by index ("her", "his").
@export var possessives: PackedStringArray = PackedStringArray()
## Gear wares per trader (6).
@export var ware_slots: int = 6
## Of those, the ones drawn from the character's favored types (slots 1-2).
@export var favored_slots: int = 2
## The gear markup in percent (25: value × 125 % × jitter).
@export var markup: int = 25
## A ware's jitter in whole percent (min, max: 90-110), fixed per ware.
@export var jitter: Vector2i = Vector2i(90, 110)
## The gear rarity weights of the wares (CHEST: 45 / 35 / 17 / 3 / 0), by Enums.Rarity.
@export var gear_weights: PackedFloat32Array = PackedFloat32Array([45.0, 35.0, 17.0, 3.0, 0.0])
## What a sale pays, as a share of value (0.4, floored, at least 1).
@export var sell_rate: float = 0.4
## What a valuable sells for, as a share of value (1.0: the Radiant Shard).
@export var valuable_sell_rate: float = 1.0
## The fixed-price supply rows (Health Potion ×5 at 12 g...).
@export var supplies: Array[TraderSupply] = []
## The rumor's price (40 g; +1 Lair Intel, not sold at Intel 3).
@export var rumor_price: int = 40
## Gear slots re-rolled at each stage change (2).
@export var restock_count: int = 2
## Entries kept in "Sold this visit" (10).
@export var buyback_size: int = 10
## The opening line ("{name} spreads out {possessive} wares.").
@export var open_line: String = ""
## The rumor row's text at Intel 3 ("Nothing you don't already know.").
@export var rumor_done_line: String = ""
## BE phase B5 (additive): the gear base types a trader stocks in its slots past the favored ones, in a fixed order
## (the draw order depends on it): every gear type of the hunt (GDD §13.6 "any of the 21 bases"; M3a's 10). Empty =
## the bases PoiSetup.gear_bases hands the session.
@export var gear_pool: Array[ItemDef] = []
