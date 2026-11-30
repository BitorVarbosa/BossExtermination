class_name StatModifier
extends RefCounted
## One modifier of a Stat in the Kryzarel model (foundation spec §2.2): a value, a type, a sort order (the type's value
## unless set) and a source that removes a whole grant at once (an equipment grant, a condition instance). Modifiers
## are never saved: they are rebuilt from their sources (foundation spec §7.3). Treat one as immutable once added: a
## Stat caches its value and keeps its modifiers sorted by [member order] at insertion time, so a later edit of a
## modifier is not seen (remove it and add a new one instead).

## The amount: flat units, or a fraction for the percent types (0.1 = +10 %).
var value: float = 0.0
## How [member value] applies. Until [member order] is set explicitly, the order follows this type.
var type: Enums.StatModType = Enums.StatModType.FLAT
## Sort key inside the stat (equal orders keep insertion order): [code]int(type)[/code] until it is set explicitly
## (ARCHITECTURE §5.3), so a [member type] set after construction also moves the modifier to its type's place in the
## fold. Set it before the modifier is added to a stat.
var order: int:
	get:
		return _order if _order_is_set else int(type)
	set(v):
		_order = v
		_order_is_set = true
## Identity token for Stat.remove_all_from_source (compared by identity); may be null.
var source: Object = null

# The explicitly set order; [member order] reads it once _order_is_set is true.
var _order: int = 0
var _order_is_set: bool = false


## A modifier of [param amount] and [param mod_type] tagged with [param mod_source]; its order is the type's value.
func _init(amount: float = 0.0, mod_type: Enums.StatModType = Enums.StatModType.FLAT,
		mod_source: Object = null) -> void:
	value = amount
	type = mod_type
	source = mod_source
