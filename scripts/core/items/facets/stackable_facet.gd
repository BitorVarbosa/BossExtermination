class_name StackableFacet
extends ItemFacet
## Lets copies of an item share one bag slot, up to [member max_stack] (items spec §2.9). Without it an item's max
## stack is 1 ([method ItemDef.max_stack]); equipment never stacks.

## Maximum copies per stack (at least 1).
@export_range(1, 999, 1, "or_greater") var max_stack: int = 1
