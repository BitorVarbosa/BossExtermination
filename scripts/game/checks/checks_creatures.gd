class_name ChecksCreatures
extends ContentChecks
## The creatures module's content validators (BE phase B0 stub; GDD §18.9): creature templates (the AI, map and look
## fields, a resolvable drop table), behaviours and dispositions, spawn tables, champions. Owned by B3; B0 left it
## returning no problems.


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "creatures"


## The problems of one loaded resource (ContentChecks.check).
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content).
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
