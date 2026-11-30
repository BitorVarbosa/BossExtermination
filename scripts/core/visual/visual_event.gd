class_name VisualEvent
extends RefCounted
## One recorded visual beat. The simulation records it at the moment the visible change happens and the replay plays
## the beats in that order with no authority over game state (ARCHITECTURE §6.2; DECISIONS P1, T6). LUNGE and
## PROJECTILE carry [member impacts], the feedback played at their climax. Subjects are stable per-run entity ids that
## are never reused, so a replayed beat can never hit the wrong view (README D2; Unity keyed beats by recycled slot
## indices). Build events with the static constructors, one per Enums.VisualKind; they fill exactly the fields the
## kind's row of ARCHITECTURE §6.2 lists (plus the documented additions).

## Proposed: the message-log tone of a combat line (UI_DESIGN 8.5 rule 7: the `text` colour).
const TONE_COMBAT := &"combat"
## Proposed: the message-log tone of a loot line (gold).
const TONE_LOOT := &"loot"
## Proposed: the message-log tone of a neutral line (info).
const TONE_INFO := &"info"
## Proposed: the message-log tone of a line about a threat to the player: damage to you, your death, harmful
## conditions on you, being noticed (danger).
const TONE_DANGER := &"danger"
## The message-log tone of a progress line: XP and level-ups (the `xp` colour; ARCHITECTURE §16).
const TONE_PROGRESS := &"progress"
## Proposed: the [member tag] of a LUNGE made by [method bump]: an interaction bump (a chest, the stash chest), which
## the replay plays shorter and without an impact (UI_DESIGN 8.2 "Bump interaction").
const BUMP_TAG := &"bump"

## What the event shows.
var kind: Enums.VisualKind = Enums.VisualKind.LOG
## The subject's entity id (0 = none).
var entity_id: int = 0
## A second entity's id (0 = none): the bumped entity of a [method bump], the pile or chest a PICKUP came from, the
## entity a CAST picked.
var target_id: int = 0
## Start cell (MOVE, LUNGE, PROJECTILE, TELEPORT; CAST: the caster's cell); SHAKE: the cell the hit came from; PICKUP:
## the cell the items left (the pile's or the chest's).
var from: Vector2i = Vector2i.ZERO
## End, target or popup cell; SHAKE: the victim's cell; CAST: the aim.
var to: Vector2i = Vector2i.ZERO
## NUMBER: the number shown; HP and MANA: the current value.
var amount: float = 0.0
## NUMBER and SHAKE: 1 = crit; DEATH: 1 = corpse; ATTACH and DETACH: the condition instance uid; HP and MANA: the
## rounded maximum; PICKUP: the count; LEVEL_UP: the new level; CAST: 1 = an item cast.
var int_value: int = 0
## NUMBER: the element id; PROJECTILE: the projectile tag; ATTACH and DETACH: the attachment id; LOG: the tone;
## LUNGE: [constant BUMP_TAG] for an interaction bump; PICKUP: the item id; CAST: the skill id.
var tag: StringName = &""
## POPUP, LOG and PICKUP: the text; NUMBER: a prefix ("+" for heals).
var text: String = ""
## NUMBER, POPUP and FLASH colour; PICKUP: the item's rarity colour, or the gold token for currency (UI_DESIGN 8.3);
## CAST: the skill's cast colour.
var color: Color = Color.WHITE
## PROJECTILE: the missile sprite; PICKUP: the item icon.
var texture: Texture2D = null
## LUNGE and PROJECTILE: the beats played at the motion's climax, in order (VisualRecorder.set_carrier fills it).
var impacts: Array[VisualEvent] = []
## Addition (DECISIONS CU19): IMPACT: the cells of the area the skill hit.
var cells: Array[Vector2i] = []
## Addition: HP and MANA: the exact maximum. A maximum can be fractional (a percent bonus: 55.20), and a bar drawn
## against the rounded [member int_value] disagreed with the run (the autoplay checker's "HP 46.65/55.00 (run
## 46.65/55.20)"). [member int_value] keeps the rounded maximum, which the visual log's pins read.
var maximum: float = 0.0
## Addition (DECISIONS JU5; ARCHITECTURE §39.3): LUNGE and PROJECTILE: the attacker's weapon class, which swing or
## release the replay plays (VisualFacts.weapon_class_of: [code]&"blade"[/code], [code]&"blunt"[/code],
## [code]&"light"[/code], [code]&"bow"[/code], [code]&"throw"[/code]; [code]&""[/code] for a spell's missile or a bump).
## Not part of the visual log's pins.
var weapon_class: StringName = &""
## Addition (JU5): SHAKE, FLASH and DEATH: the victim's body family, which hit and death the replay plays
## (VisualFacts.body_of: [code]&"flesh"[/code], [code]&"humanoid"[/code], [code]&"armor"[/code], [code]&"bone"[/code],
## [code]&"soft"[/code], [code]&"insect"[/code], [code]&"big"[/code]).
var body: StringName = &""
## Addition (JU5): CAST and IMPACT: the skill's element; SHAKE: the hit's element (VisualFacts.element_key:
## [code]&"fire"[/code], [code]&"cold"[/code], [code]&"lightning"[/code], [code]&"poison"[/code], [code]&"holy"[/code],
## [code]&"shadow"[/code], [code]&"slashing"[/code]; [code]&""[/code] for none).
var element: StringName = &""
## Addition (JU5): POPUP: the definition a popup is about, where its sound depends on it: the condition of a condition
## popup (CombatText.POPUP_CONDITION); [code]&""[/code] otherwise.
var def_id: StringName = &""
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.4): true on the events that show a boss: its DEATH
## (DeathService: the replay plays its own death cue, ReplayCues' boss_death, and holds it like a won bout's last
## kill) and its first-sight LOG line (Bosses.note_seen: the HUD shows the boss's banner, the replay the champion's
## roar). Its appearance needs none: the view reads Entity.boss when it builds the boss's view (the larger halo, its
## named form's drawing). Not part of the visual log's pins.
var boss: bool = false
## BE phase B0 (GDD §18.3 "Unseen beats take no time"): true when the hero could see this beat: its cells lie in the
## hero's visible cells before or after its round. The recorder stamps it at the round's close (step 8, B7's
## VisualRecorder); until then it stays true, so DD's replay plays every beat as before. The beat compiler gives an
## unseen beat 0 s, no cue, no drawing and no log line, unless it is an ANNOUNCE. Not part of the visual log's pins.
var seen: bool = true


## MOVE: entity [param id] walked one cell, from [param from_cell] to [param to_cell].
static func move(id: int, from_cell: Vector2i, to_cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.MOVE, id)
	ev.from = from_cell
	ev.to = to_cell
	return ev


## LUNGE: entity [param id] bumps from [param from_cell] toward [param to_cell] and back (melee, interaction); its
## impacts play at the apex.
static func lunge(id: int, from_cell: Vector2i, to_cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.LUNGE, id)
	ev.from = from_cell
	ev.to = to_cell
	return ev


## Proposed: a LUNGE tagged [constant BUMP_TAG]: entity [param id] bumps from [param from_cell] into the interactable
## [param bumped_id] on [param to_cell] (a chest, the stash chest). It carries no impacts.
static func bump(id: int, from_cell: Vector2i, to_cell: Vector2i, bumped_id: int = 0) -> VisualEvent:
	var ev := lunge(id, from_cell, to_cell)
	ev.target_id = bumped_id
	ev.tag = BUMP_TAG
	return ev


## PROJECTILE: entity [param id] shoots [param sprite] (null = the view's default) from [param from_cell] to
## [param to_cell], tagged [param projectile_tag]; its impacts play on arrival.
static func projectile(id: int, from_cell: Vector2i, to_cell: Vector2i, sprite: Texture2D = null,
		projectile_tag: StringName = &"") -> VisualEvent:
	var ev := _make(Enums.VisualKind.PROJECTILE, id)
	ev.from = from_cell
	ev.to = to_cell
	ev.texture = sprite
	ev.tag = projectile_tag
	return ev


## TELEPORT: entity [param id] blinked from [param from_cell] to [param to_cell].
static func teleport(id: int, from_cell: Vector2i, to_cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.TELEPORT, id)
	ev.from = from_cell
	ev.to = to_cell
	return ev


## NUMBER: [param number_value] over [param cell] for the victim [param id] (damage after resistance, or the HP a
## heal actually restored, DECISIONS G12), in [param number_color], tagged with the element id [param element_id];
## [param crit] marks a critical hit; [param prefix] is "+" for heals.
static func number(id: int, cell: Vector2i, number_value: float, number_color: Color = Color.WHITE,
		element_id: StringName = &"", crit: bool = false, prefix: String = "") -> VisualEvent:
	var ev := _make(Enums.VisualKind.NUMBER, id)
	ev.to = cell
	ev.amount = number_value
	ev.color = number_color
	ev.tag = element_id
	ev.int_value = 1 if crit else 0
	ev.text = prefix
	return ev


## POPUP: [param popup_text] in [param popup_color] over [param cell], attached to entity [param id] ("Warded",
## "Immune", "Resisted", a condition name, "Level up!"; DECISIONS P6).
static func popup(id: int, cell: Vector2i, popup_text: String, popup_color: Color = Color.WHITE) -> VisualEvent:
	var ev := _make(Enums.VisualKind.POPUP, id)
	ev.to = cell
	ev.text = popup_text
	ev.color = popup_color
	return ev


## SHAKE: entity [param id] reacts to a hit. Proposed optional parameters: the hit came from [param from_cell] and
## struck [param to_cell] (the replay shakes along that direction, UI_DESIGN 8.2; equal cells, the default, mean no
## direction, such as a damage tick), and [param crit] widens the shake.
static func shake(id: int, from_cell: Vector2i = Vector2i.ZERO, to_cell: Vector2i = Vector2i.ZERO,
		crit: bool = false) -> VisualEvent:
	var ev := _make(Enums.VisualKind.SHAKE, id)
	ev.from = from_cell
	ev.to = to_cell
	ev.int_value = 1 if crit else 0
	return ev


## FLASH: entity [param id] flashes [param flash_color] (a hit flash).
static func flash(id: int, flash_color: Color = Color.WHITE) -> VisualEvent:
	var ev := _make(Enums.VisualKind.FLASH, id)
	ev.color = flash_color
	return ev


## DEATH: entity [param id] died; [param corpse] true when it stays as a corpse, false when it vanishes.
static func death(id: int, corpse: bool) -> VisualEvent:
	var ev := _make(Enums.VisualKind.DEATH, id)
	ev.int_value = 1 if corpse else 0
	return ev


## SPAWN: entity [param id] appears on [param cell] (floor build, drop, summon).
static func spawn(id: int, cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.SPAWN, id)
	ev.to = cell
	return ev


## DESPAWN: entity [param id] on [param cell] is removed (pickup, chest opened, corpse consumed, vanish).
static func despawn(id: int, cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.DESPAWN, id)
	ev.to = cell
	return ev


## ATTACH: the aura [param attachment_id] of the condition instance [param instance_uid] turns on for entity
## [param id] (README E14).
static func attach(id: int, attachment_id: StringName, instance_uid: int) -> VisualEvent:
	var ev := _make(Enums.VisualKind.ATTACH, id)
	ev.tag = attachment_id
	ev.int_value = instance_uid
	return ev


## DETACH: the aura [param attachment_id] of the condition instance [param instance_uid] turns off for entity
## [param id].
static func detach(id: int, attachment_id: StringName, instance_uid: int) -> VisualEvent:
	var ev := _make(Enums.VisualKind.DETACH, id)
	ev.tag = attachment_id
	ev.int_value = instance_uid
	return ev


## HP: entity [param id]'s displayed HP becomes [param current_value] of [param maximum_value] now
## ([member int_value] holds the maximum rounded half to even, [member maximum] the exact one).
static func hp(id: int, current_value: float, maximum_value: float) -> VisualEvent:
	var ev := _make(Enums.VisualKind.HP, id)
	ev.amount = current_value
	ev.int_value = Num.round_to_int(maximum_value)
	ev.maximum = maximum_value
	return ev


## MANA: entity [param id]'s displayed mana becomes [param current_value] of [param maximum_value] now (rounded in
## [member int_value], exact in [member maximum]).
static func mana(id: int, current_value: float, maximum_value: float) -> VisualEvent:
	var ev := _make(Enums.VisualKind.MANA, id)
	ev.amount = current_value
	ev.int_value = Num.round_to_int(maximum_value)
	ev.maximum = maximum_value
	return ev


## Addition: HP and MANA: the maximum a bar is drawn against: the exact [member maximum], or the rounded
## [member int_value] for an event built without it.
func bar_maximum() -> float:
	return maximum if maximum > 0.0 else float(int_value)


## CONDITIONS: entity [param id]'s condition list changed (status icons refresh).
static func conditions(id: int) -> VisualEvent:
	return _make(Enums.VisualKind.CONDITIONS, id)


## OPEN: the chest [param id] opened (sprite swap to its template's open_texture).
static func open(id: int) -> VisualEvent:
	return _make(Enums.VisualKind.OPEN, id)


## PICKUP: entity [param id] picked up [param pickup_count] items shown with [param icon] and [param label]
## (fly-to-bag feedback; the label is "Scroll of Frost", "Health Potion ×2" or "+3 Gold", UI_DESIGN 8.3). Proposed
## optional parameters: [param source_id] is the pile or chest they came from ([member target_id]), [param item_id]
## the item's id ([member tag]) and [param item_color] its colour ([member color]: the rarity colour, gold for
## currency; ItemPiles.pickup_event picks it).
static func pickup(id: int, icon: Texture2D, pickup_count: int, label: String, source_id: int = 0,
		item_id: StringName = &"", item_color: Color = Color.WHITE) -> VisualEvent:
	var ev := _make(Enums.VisualKind.PICKUP, id)
	ev.texture = icon
	ev.int_value = pickup_count
	ev.text = label
	ev.target_id = source_id
	ev.tag = item_id
	ev.color = item_color
	return ev


## LOG: the message-log line [param line] with [param tone] (a TONE_* constant), shown when the beat replays
## (ARCHITECTURE §6.3). Named log_line because [code]log[/code] is a GDScript global function.
static func log_line(line: String, tone: StringName = TONE_INFO) -> VisualEvent:
	var ev := _make(Enums.VisualKind.LOG, 0)
	ev.text = line
	ev.tag = tone
	return ev


## LEVEL_UP: the player reached [param new_level]; [param player_id] is the player's entity id (0 = unknown).
static func level_up(new_level: int, player_id: int = 0) -> VisualEvent:
	var ev := _make(Enums.VisualKind.LEVEL_UP, player_id)
	ev.int_value = new_level
	return ev


## Addition (integration review): CAST: entity [param id] on [param from_cell] casts the non-basic skill
## [param skill_id] aimed at [param aim_cell] (its own cell for a SELF skill), in [param cast_color]; [param picked_id]
## is the entity it picked (0 = none) and [param from_item] marks a scroll or wand. Recorded before the cast's cost and
## effects, so the replay plays the cast pulse (before a projectile), the self cast (before an aura) and the blast
## burst (the area: TargetResolver.cells of the skill's step 0 at [member to]) of UI_DESIGN 8.2.
static func cast(id: int, from_cell: Vector2i, aim_cell: Vector2i, skill_id: StringName,
		cast_color: Color = Color.WHITE, picked_id: int = 0, from_item: bool = false) -> VisualEvent:
	var ev := _make(Enums.VisualKind.CAST, id)
	ev.from = from_cell
	ev.to = aim_cell
	ev.tag = skill_id
	ev.color = cast_color
	ev.target_id = picked_id
	ev.int_value = 1 if from_item else 0
	return ev


## Addition (DECISIONS CU19; ARCHITECTURE §35.2): IMPACT: the skill [param skill_id] cast by entity [param id] hit
## [param area_cells]; the replay draws the skill's impact sprite on each (UI_DESIGN 28.3).
static func impact(id: int, skill_id: StringName, area_cells: Array[Vector2i]) -> VisualEvent:
	var ev := _make(Enums.VisualKind.IMPACT, id)
	ev.tag = skill_id
	ev.cells = area_cells.duplicate()
	return ev


## BE phase B0 (GDD §18.3): ANNOUNCE: the world announcement [param announcement_id] (a stage change, a warning, a
## structure destroyed, Lair Intel gained...; the ids are the announcing module's) with [param announce_text]. It plays
## even when unseen: banners and toasts come from GDD §15 and §16.
static func announce(announcement_id: StringName, announce_text: String) -> VisualEvent:
	var ev := _make(Enums.VisualKind.ANNOUNCE, 0)
	ev.tag = announcement_id
	ev.text = announce_text
	return ev


## BE phase B0 (GDD §12.6, §18.3): CONVERT: the creature [param old_id] dissolves on [param cell] and its Illuminated
## variant [param new_id] appears there, in one beat. Named convert_beat because [code]convert[/code] is a GDScript
## global function.
static func convert_beat(old_id: int, new_id: int, cell: Vector2i) -> VisualEvent:
	var ev := _make(Enums.VisualKind.CONVERT, old_id)
	ev.target_id = new_id
	ev.from = cell
	ev.to = cell
	return ev


## Proposed: the kind's name (Enums.VisualKind key), for logs and test messages.
func kind_name() -> String:
	var names: Array = Enums.VisualKind.keys()
	if kind < 0 or kind >= names.size():
		return "KIND_%d" % kind
	var key: String = names[kind]
	return key


## A one-line description for debugging and test failure messages, e.g. "MOVE #3 (1, 2)->(2, 2)".
func _to_string() -> String:
	var out := "%s #%d" % [kind_name(), entity_id]
	match kind:
		Enums.VisualKind.MOVE, Enums.VisualKind.LUNGE, Enums.VisualKind.PROJECTILE, Enums.VisualKind.TELEPORT:
			out += " %s->%s" % [from, to]
		Enums.VisualKind.CAST:
			out += " %s %s->%s" % [tag, from, to]
		Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN:
			out += " %s" % to
		Enums.VisualKind.LOG, Enums.VisualKind.POPUP, Enums.VisualKind.PICKUP, Enums.VisualKind.ANNOUNCE:
			out += " \"%s\"" % text
		Enums.VisualKind.CONVERT:
			out += " ->#%d %s" % [target_id, to]
	if not impacts.is_empty():
		out += " +%d impacts" % impacts.size()
	return out


static func _make(event_kind: Enums.VisualKind, id: int) -> VisualEvent:
	var ev := VisualEvent.new()
	ev.kind = event_kind
	ev.entity_id = id
	return ev
