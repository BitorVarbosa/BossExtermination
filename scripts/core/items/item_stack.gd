class_name ItemStack
extends RefCounted
## A stack of one item in a slot, on a floor pile or in a chest (items spec §2.16; ARCHITECTURE §5.3). Its uid is
## run-unique and survives moves, so the UI, targeting and actions name "this stack" by uid and an item is always used
## from the stack the player chose (DECISIONS G25; README G3).

# Last uid handed out: a process-wide counter, so uids are unique within every run (UI and action references only,
# never part of a state checksum).
static var _last_uid: int = 0

## The item (never null in a valid stack).
var def: ItemDef
## How many: 1..def.max_stack() in an inventory; any positive count on a pile or in a chest.
var count: int = 0
## Run-unique id, assigned at creation and kept across moves.
var uid: int = 0


## A new stack of [param amount] [param item_def] with a fresh uid.
func _init(item_def: ItemDef = null, amount: int = 1) -> void:
	_last_uid += 1
	uid = _last_uid
	def = item_def
	count = amount
