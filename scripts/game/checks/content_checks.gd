class_name ContentChecks
extends RefCounted
## The base of a module's content validators (BE phase B0; GDD §18.9 "Content"). DB (scripts/game/db.gd, frozen for
## phase B) owns one instance of each module's subclass and calls it for every resource it loads ([method check]) and
## once over the whole index after that ([method check_content]); every problem it returns is a content error, shown
## by the boot screen and failing the tests (DB.errors). Each module owns its subclass: checks_heroes.gd (B2),
## checks_creatures.gd (B3), checks_world.gd (B4), checks_pois.gd (B5), checks_bosses.gd (B6).
##
## Rules for the subclasses: never push_error (DB reports); return one readable message per problem; skip resources
## that are not the module's; and keep [method check_content] true on any subset of the content (tests load scratch
## folders): check what is there, never require that a given id exists.


## The module's name, used as the "path" of the problems [method check_content] reports ("heroes").
func module_name() -> String:
	return "content"


## Virtual: the problems of one loaded resource [param res] (a Definition or any other resource under res://data);
## empty when it passes or is not this module's. Base: none.
func check(_res: Resource) -> PackedStringArray:
	return PackedStringArray()


## Virtual: the problems found across the whole loaded content (cross-references, counts, pools); [param db] is the DB
## node that just loaded it (use its get_def and all; never the autoload, which may be another instance in tests).
## Base: none.
func check_content(_db: Node) -> PackedStringArray:
	return PackedStringArray()
