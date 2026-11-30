class_name ChecksHeroes
extends ContentChecks
## The heroes module's content validators (BE phase B0 stub; GDD §18.9): characters (4-8 abilities, exactly one of
## skill or passive each, non-decreasing unlock levels, one at level 1), hero abilities inside §8.10's bands, items,
## affixes, drop tables and loot pools, conditions. Owned by B2; B0 left it returning no problems.


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "heroes"


## The problems of one loaded resource (ContentChecks.check).
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content).
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
