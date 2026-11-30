class_name ChecksPois
extends ContentChecks
## The POIs module's content validators (BE phase B0 stub; GDD §18.9): PoiDefs per kind, NpcDefs, TraderDef.names
## (6 names with their possessives), quests that resolve (giver, target, rings, texts), QuestRules' slots and fixed
## quests. Owned by B5; B0 left it returning no problems.


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "pois"


## The problems of one loaded resource (ContentChecks.check).
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content).
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
