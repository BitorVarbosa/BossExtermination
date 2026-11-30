class_name PartyStrip
extends Control
## The Character window's party strip (UI_DESIGN 13.13; ARCHITECTURE §20.8, M20): under the tab bar, `[`, one chip per
## party member (the hero first, then the members in slot order: a 22×22 portrait crop, the name and the level; a
## member's portrait has the `ally` frame), `]`, and the members' keys at the right. The shown character's chip is
## pressed. A click, or `[` / `]` in the window, chooses who the window shows.

## A chip was clicked: 0 = the hero, else the member's entity id.
signal chosen(member_id: int)

## Proposed: the strip's height.
const HEIGHT := 26.0
## Proposed: the space under the strip before the tab content.
const GAP := 6.0
## Proposed: a chip's portrait crop.
const PORTRAIT := 22.0

var _ctx: DungeonContext = null
var _shown: int = 0
var _row: HBoxContainer
var _keys: Label
var _chips: Array[Button] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, HEIGHT)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override(&"separation", 4)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_keys = MenuScreen.make_label("", &"MicroLabel")
	add_child(_keys)


## Binds the strip to [param ctx]'s run.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	refresh()


## Shows [param member_id] as the pressed chip (0 = the hero).
func set_shown(member_id: int) -> void:
	_shown = member_id
	refresh()


## True when the run has members (the strip shows only then).
func has_party() -> bool:
	return _ctx != null and _ctx.run != null and _ctx.run.party != null \
			and not _ctx.run.party.guild_members().is_empty()


## The ids the strip lists in order: 0 (the hero), then each member's (tests, `[` and `]`).
func order() -> Array[int]:
	var ids: Array[int] = [0]
	if has_party():
		for member: Entity in _ctx.run.party.guild_members():
			ids.append(member.id)
	return ids


## Rebuilds the chips.
func refresh() -> void:
	for child: Node in _row.get_children():
		child.queue_free()
	_chips.clear()
	visible = has_party()
	if not visible:
		return
	_row.add_child(KeyCap.new("["))
	var run := _ctx.run
	_row.add_child(_chip(0, run.player, "%s %d" % [run.profile.name, run.profile.level]))
	for member: Entity in run.party.guild_members():
		var record := run.party.record_of(member)
		var level := record.level if record != null else 1
		_row.add_child(_chip(member.id, member, "%s %d" % [member.member_name, level]))
	_row.add_child(KeyCap.new("]"))
	var keys := PackedStringArray()
	for i: int in run.party.guild_members().size():
		keys.append(DungeonWindow.key_text(StringName("member_%d" % (i + 1)), "F%d" % (i + 3)))
	_keys.text = " ".join(keys)
	var keys_width := _keys.get_minimum_size().x
	MenuScreen.place(_keys, Vector2(size.x - keys_width, 7.0), Vector2(keys_width, 11.0))


func _chip(member_id: int, e: Entity, text: String) -> Button:
	var chip := Button.new()
	chip.theme_type_variation = &"PartyStripChip"
	chip.toggle_mode = true
	chip.focus_mode = Control.FOCUS_NONE
	chip.custom_minimum_size = Vector2(0, HEIGHT)
	chip.text = text
	chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	chip.set_pressed_no_signal(member_id == _shown)
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.pressed.connect(func() -> void: chosen.emit(member_id))
	var well := Panel.new()
	well.theme_type_variation = &"AllyFrame" if member_id != 0 else &"InsetPanel"
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.position = Vector2(2.0, 2.0)
	well.size = Vector2(PORTRAIT, PORTRAIT)
	well.clip_contents = true
	chip.add_child(well)
	if e != null and e.is_alive():
		var doll := DollView.new()
		doll.pixel_scale = 1
		doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		doll.position = Vector2(-5.0, -2.0)
		well.add_child(doll)
		doll.set_from_entity(e)
	_chips.append(chip)
	return chip
