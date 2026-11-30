class_name Definition
extends Resource
## Base of every content definition: a .tres under data/ with a stable string id (DECISIONS T5, ARCHITECTURE §4).
## Saves and cross-references store [member id], never a resource path (foundation spec §2.6), and definitions are
## shared, cached instances that are never mutated at runtime (CLAUDE.md rule 4). The DB autoload indexes them by
## id and fails loudly on empty or duplicate ids.

## Stable unique id ([code]&"skill.fireball"[/code]). Never change it once shipped: saves store it.
@export var id: StringName = &""
## Human display name ("Max Health"; DECISIONS C4) for tooltips, windows and the message log.
@export var display_name: String = ""
## Tooltip or inspection text (DECISIONS C3: every item, skill and condition has one).
@export_multiline var description: String = ""
## Icon for slots, tooltips and lists; may be null.
@export var icon: Texture2D
