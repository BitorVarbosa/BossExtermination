class_name ChecksWorld
extends ContentChecks
## The world module's content validators (BE phase B0 stub; GDD §18.9): WorldConfig arrays per ring, BiomeDef looks
## (one per terrain id) and ring weights, set pieces, the 128-px tile sizes. Owned by B4; B0 left it returning no
## problems.


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "world"


## The problems of one loaded resource (ContentChecks.check).
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content).
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
