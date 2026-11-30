class_name ProfilePreview
extends PanelContainer
## The character list's side card (DECISIONS UL12; UI_DESIGN 40.12): what the selected character's save holds, so the
## player sees which character is which before playing: its treasury and scrap (with the gold and scrap icons), its
## guild (a portrait each, then their names and levels) and its bag (the items' icons, five a row). The user asked for
## it on 2026-11-14 ("there is an empty space to the right of the character scroll list, maybe we can use that space to
## display existing party members on that character's save, the character's money and scrap, and their bag"). Read
## only: it shows a profile copy (SaveManager.get_profile) and changes nothing. CharacterSelectScreen places it.
## Addition (DECISIONS UL21, the user's third list of 2026-11-14: "we should be able to hover over items and party
## members to view tooltips"): a bag well shows its item's tooltip, a portrait its member's ([method member_tooltip]).

## A guild portrait's well and a bag well's side.
const PORTRAIT := 36
const WELL := 32
## The bag grid's columns.
const BAG_COLUMNS := 5
## Addition (2026-11-14, DECISIONS UL12 as amended): the members' line keeps two lines of room, so the sections never
## move with the roster.
const MEMBER_LINES := 2
## The height of a text line (the body font's 15-px row).
const LINE := 15
## The gap between wells.
const GAP := 2
## The meta holding a well's or portrait's tooltip builder (a Callable returning a TooltipContent).
const TIP_META := &"tip"

var _treasury: Label
var _scrap: Label
var _guild_title: Label
var _portraits: HFlowContainer
var _members: Label
var _bag_title: Label
var _bag: GridContainer
var _column: VBoxContainer
var _cap: int = 6


func _init() -> void:
	theme_type_variation = &"CardPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_column = VBoxContainer.new()
	_column.theme_type_variation = &"DialogColumn"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	var money := HBoxContainer.new()
	money.theme_type_variation = &"GapRow"
	money.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_treasury = MenuScreen.make_label("", &"GoldLabel")
	money.add_child(MarketScreen.with_icon(_treasury, StatIcons.GOLD))
	_scrap = MenuScreen.make_label("", &"BodyLabel")
	money.add_child(MarketScreen.with_icon(_scrap, StatIcons.SCRAP))
	_column.add_child(money)
	_guild_title = MenuScreen.make_label("", &"SectionHeader")
	_column.add_child(_guild_title)
	_portraits = HFlowContainer.new()
	_portraits.add_theme_constant_override(&"h_separation", 4)
	_portraits.add_theme_constant_override(&"v_separation", 4)
	_portraits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_portraits)
	_members = MenuScreen.make_label("", &"MutedLabel")
	_members.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_members.max_lines_visible = MEMBER_LINES
	_members.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_column.add_child(_members)
	_bag_title = MenuScreen.make_label("", &"SectionHeader")
	_column.add_child(_bag_title)
	_bag = GridContainer.new()
	_bag.columns = BAG_COLUMNS
	_bag.add_theme_constant_override(&"h_separation", GAP)
	_bag.add_theme_constant_override(&"v_separation", GAP)
	_bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_bag)


## Shows [param profile] (null clears the card).
func show_profile(profile: PlayerProfile) -> void:
	for box: Container in [_portraits, _bag]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	visible = profile != null
	if profile == null:
		return
	var game := DB.config
	_treasury.text = "Treasury %d" % profile.gold
	_scrap.text = "Scrap %d" % SmithState.scrap(profile)
	var guild := game.guild if game != null else null
	var members := profile.companions
	_guild_title.text = ("Guild · %d of %d" % [members.size(), guild.roster_cap] if guild != null else "Guild").to_upper()
	var names := PackedStringArray()
	for member: CompanionRecord in members:
		_portraits.add_child(_portrait(member))
		var role := ""
		var archetype := guild.archetype(member.archetype_id) if guild != null else null
		if archetype != null:
			role = " " + archetype.display_name
		names.append("%s%s %d%s" % [member.name, role, member.level, " (wounded)" if member.is_wounded() else ""])
	_cap = guild.roster_cap if guild != null else members.size()
	_members.text = UiFormat.SEPARATOR.join(names) if not names.is_empty() else "No members yet."
	var limits := SaveManager.limits()
	var slots := limits.bag_slots if limits != null else 25
	var bag := Inventory.new(slots)
	bag.from_records(profile.bag, DB.get_def)
	var used := 0
	for slot: int in slots:
		var stack := bag.stack_at(slot)
		if stack != null and stack.def != null:
			used += 1
		_bag.add_child(_well(stack, game))
	_bag_title.text = ("Bag · %d/%d" % [used, slots]).to_upper()


## Gives the card [param box] (its place's size): the members' line wraps at the card's inner width, so it never
## asks for more height than its lines (an autowrapped label without a width measures one letter a line). Amended
## (2026-11-14, DECISIONS UL12, the user's word: "these sections always stay at the same size"): the portraits keep
## the rows a full roster needs at this width and the members' line its two lines, whatever the roster holds, so the
## bag never moves.
func fit(box: Vector2) -> void:
	var inner := box.x
	var frame := get_theme_stylebox(&"panel")
	if frame != null:
		inner -= frame.get_margin(SIDE_LEFT) + frame.get_margin(SIDE_RIGHT)
	_members.custom_minimum_size = Vector2(maxf(0.0, inner), LINE * MEMBER_LINES)
	var per_row := maxi(1, floori((inner + 4.0) / float(PORTRAIT + 4)))
	var rows := maxi(1, ceili(maxi(1, _cap) / float(per_row)))
	_portraits.custom_minimum_size = Vector2(0, rows * (PORTRAIT + 4) - 4)
	size = box


## Addition (DECISIONS UL12; tests): the bag grid's top, in the card's pixels (the same for any roster).
func bag_top() -> float:
	return _bag.position.y + _column.position.y


## The card's texts, top to bottom (tests): the treasury, the scrap, the guild's title, its members' line, the bag's
## title.
func texts() -> PackedStringArray:
	return PackedStringArray([_treasury.text, _scrap.text, _guild_title.text, _members.text, _bag_title.text])


## How many guild portraits and bag wells holding an item it shows (tests).
func counts() -> Vector2i:
	var items := 0
	for well: Node in _bag.get_children():
		if well.has_meta(&"item"):
			items += 1
	return Vector2i(_portraits.get_child_count(), items)


# A member's portrait: its doll at 1:1 in an ally frame (a wounded one dimmed), as the main menu's Guild card draws it.
func _portrait(member: CompanionRecord) -> Control:
	var well := Panel.new()
	well.theme_type_variation = &"InsetPanel" if member.is_wounded() else &"AllyFrame"
	well.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	well.clip_contents = true
	_hoverable(well, member_tooltip.bind(member))
	var doll := DollView.new()
	doll.pixel_scale = 1
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll.set_from_member(member, DB.config, DB.get_def)
	if member.is_wounded():
		doll.modulate.a = 0.5
	well.add_child(doll)
	var side := doll.custom_minimum_size
	MenuScreen.place(doll, ((Vector2(PORTRAIT, PORTRAIT) - side) / 2.0).floor(), side)
	return well


# A bag slot: the item's icon in a well framed in its rarity colour, with its count when it stacks; an empty inset well
# for an empty slot.
func _well(stack: ItemStack, game: GameConfig) -> Control:
	if stack == null or stack.def == null:
		var empty := Panel.new()
		empty.theme_type_variation = &"InsetPanel"
		empty.custom_minimum_size = Vector2(WELL, WELL)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return empty
	var well := GoodsTile.well(stack.def, game, Vector2(WELL, WELL))
	well.set_meta(&"item", stack.def.id)
	_hoverable(well, ItemTooltips.build.bind(stack.def, null, stack.count, ItemTooltips.CONTEXT_KIT))
	if stack.count > 1:
		var count := MenuScreen.make_label(str(stack.count), &"MicroLabel")
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.position = Vector2(0, WELL - 11)
		count.size = Vector2(WELL - 2, 11)
		well.add_child(count)
	return well


## Addition (DECISIONS UL21; tests): the tooltip a portrait or a bag well shows when hovered (null for none).
static func tooltip_of(control: Control) -> TooltipContent:
	if control == null or not control.has_meta(TIP_META):
		return null
	return (control.get_meta(TIP_META) as Callable).call() as TooltipContent


## Addition (DECISIONS UL21; tests): the guild's portraits and the bag's wells that hold an item, in order.
func hover_targets() -> Array[Control]:
	var out: Array[Control] = []
	for box: Container in [_portraits, _bag]:
		for child: Node in box.get_children():
			if child.has_meta(TIP_META):
				out.append(child as Control)
	return out


## Addition (DECISIONS UL21): a guild member's tooltip on the side card: its name in the ally colour, its level and
## role, wounded or not, its wage behind the gold icon, what it wears and its record.
static func member_tooltip(member: CompanionRecord) -> TooltipContent:
	var tip := TooltipContent.new()
	if member == null:
		return tip
	var guild := DB.config.guild if DB.config != null else null
	var archetype := guild.archetype(member.archetype_id) if guild != null else null
	var role := " " + archetype.display_name if archetype != null else ""
	tip.titled(member.name, UiPalette.ALLY, "Level %d%s%s" % [member.level, role,
			" · married" if member.is_spouse() else ""])
	tip.section()
	if member.is_wounded():
		tip.row("Wounded: sits out its next run.", UiPalette.WARNING)
	if guild != null:
		tip.row("Wage %d a run" % Payroll.wage_of(member, guild), UiPalette.GOLD, false, StatIcons.GOLD)
	var gear := PackedStringArray()
	for entry: Dictionary in member.equipment:
		var def := DB.item(StringName(str(entry.get("item", ""))))
		if def != null:
			gear.append(ItemText.item_name(def))
	tip.row("Wears: %s" % (", ".join(gear) if not gear.is_empty() else "nothing"), UiPalette.TEXT_MUTED)
	var record := member.record
	tip.row("Runs %d · kills %d · falls %d" % [int(record.get("runs", 0)), int(record.get("kills", 0)),
			int(record.get("falls", 0))], UiPalette.TEXT_MUTED)
	return tip


# Makes [param control] show [param builder]'s tooltip while hovered (the Overlay's delay and placement).
static func _hoverable(control: Control, builder: Callable) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.tooltip_text = ""
	control.set_meta(TIP_META, builder)
	control.mouse_entered.connect(func() -> void:
		var content := tooltip_of(control)
		if content != null and not content.is_empty():
			Overlay.show_tooltip(control, content))
	control.mouse_exited.connect(Overlay.hide_tooltip.bind(control))
