class_name ChecksBosses
extends ContentChecks
## The bosses module's content validators (BE phase B0 stub; GDD §18.9): every BossDef resolves its biome, structure,
## kit, phases and director rules; StructureDefs; DirectorRule arrays (6 stages). Owned by B6; B0 left it returning no
## problems.


## The module key its content-wide problems are reported under.
func module_name() -> String:
	return "bosses"


## The problems of one loaded resource (ContentChecks.check).
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## The problems across the loaded content (ContentChecks.check_content).
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
