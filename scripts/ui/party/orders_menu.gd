class_name OrdersMenu
extends VBoxContainer
## The orders menu (UI_DESIGN 13.11; ARCHITECTURE §20.8, M20): O, a party frame's chip or its right click open it; a
## 216-px MenuPanel at the map's right (x = MapW − 224, y 150, compact 120) with the explainer TipPanel 8 px under it.
## The who row picks the member (0 = everyone, 1…3 = the slots); a letter gives the order and closes the menu
## (F Follow me, H Hold position, A Attack…, R Regroup); Up/Down + Enter do the same; Esc closes. Orders are free
## (RunSession.order, DECISIONS G20) and work during the replay; each logs one line ("Brannoc holds.", "Everyone
## follows you."). Go to, Scout and the stance row come with phase 3 and are not shown before it.
##
## Attack… opens the menu's own target page (amended UI_DESIGN 13.11: the targeting mode of section 7 is a skill
## cast's; an order needs only an enemy): the hostiles in view, nearest first, numbered 1…9; a digit, Up/Down + Enter
## or a click orders the attack; Esc goes back. A modal on the Overlay's stack with a clear scrim, so the world keeps
## its picture.
##
## Addition (DECISIONS MS5, MS6; UI_DESIGN 38.2): Cast… (C), for one chosen member, opens the skill page (its known
## skills with their icons and state, numbered 1…9; X cancels a waiting request), then for an aimed skill the cast's
## target page (MemberSkills.targets: allies most wounded first, or the hostiles the party sees, nearest the member
## first). A self skill is asked at once. The member's skill book opens the target page directly ([method open_cast]).
## Asking is free (RunSession.request_cast) and logs "Sylla will cast Mend Ally on you.".

## Emitted when the menu closed (an order given, Esc).
signal closed

## Proposed: the menu's width.
const WIDTH := 216
## Proposed: the gap kept from the sidebar (x = MapW − 224).
const RIGHT_GAP := 8
## Proposed: the menu's top (regular, compact).
const TOP := 150
const TOP_COMPACT := 120
## Proposed: the gap between the menu and its explainer.
const EXPLAINER_GAP := 8
## Addition (DECISIONS MS6): the Cast… row's value among the order rows (no CompanionOrder: a request, not an order).
const CAST := 100
## Addition (MS6): the menu's pages.
const PAGE_ORDERS := &"orders"
const PAGE_ATTACK := &"attack"
const PAGE_SKILLS := &"skills"
const PAGE_CAST := &"cast"
## Addition (MS6): the height of a skill row (its 32-px icon).
const SKILL_ROW_HEIGHT := 34
## Proposed: the orders of phase 1, in menu order: [order, label, key letter]. Addition (MS6): Cast… after Attack….
const ROWS: Array = [
	[Enums.CompanionOrder.FOLLOW, "Follow me", "F"],
	[Enums.CompanionOrder.HOLD, "Hold position", "H"],
	[Enums.CompanionOrder.ATTACK, "Attack…", "A"],
	[CAST, "Cast…", "C"],
	[Enums.CompanionOrder.REGROUP, "Regroup", "R"],
]
## Proposed: what each order does and what it turns into, for the explainer (GU21).
const EXPLAINS := {
	Enums.CompanionOrder.FOLLOW: ["Stays within 2 cells of you and fights what comes near the party.",
			"The default order."],
	Enums.CompanionOrder.HOLD: ["Never leaves this cell; attacks what it reaches from here. Still swaps with you.",
			"Until another order."],
	Enums.CompanionOrder.ATTACK: ["Goes for one enemy, keeping range when it shoots, and uses its best skill.",
			"Then the previous order returns."],
	Enums.CompanionOrder.REGROUP: ["Breaks off and comes back to you, ignoring enemies unless blocked.",
			"Then it follows you."],
	Enums.CompanionOrder.GO_TO: ["Walks to the cell you pick, through ground you have explored, and holds there.",
			"Then it holds that cell."],
	Enums.CompanionOrder.SCOUT: ["Explores ahead, up to 12 cells from you, keeping out of reach of enemies.",
			"It reports the first new enemy it sees, then regroups."],
	CAST: ["Asks it to cast one of its skills: it walks into range if it must, and waits out a cooldown.",
			"Its order stays. The request lapses after 10 of its turns."],
}

var _ctx: DungeonContext = null
var _who: int = 0
var _selected: int = 0
var _page: StringName = PAGE_ORDERS
var _targets: Array[Entity] = []
# MS6: the skill page's skills and the skill the cast's target page is for; true when the skill book opened the target
# page directly (Esc then closes the menu).
var _skills: Array[SkillDef] = []
var _cast_skill: SkillDef = null
var _cast_direct: bool = false
var _closing: bool = false
var _panel: PanelContainer
var _column: VBoxContainer
var _explainer: PanelContainer
var _explain_column: VBoxContainer
var _row_buttons: Array[Button] = []


## Opens the menu on [param ctx] for [param member_id] (0 = everyone), or returns null without a living member.
static func open_for(ctx: DungeonContext, member_id: int = 0) -> OrdersMenu:
	if ctx == null or ctx.run == null or ctx.run.party == null or ctx.run.party.living().is_empty():
		if ctx != null:
			ctx.toast("Nobody in your party can take orders.", &"warning")
		return null
	var menu := OrdersMenu.new()
	menu._ctx = ctx
	menu._who = member_id if ctx.run.party.member_by_id(member_id) != null else 0
	menu._build()
	Overlay.push_modal(menu, &"", false)
	menu._place()
	return menu


## Addition (DECISIONS MS6): opens the menu on the cast's target page for [param member_id] and [param skill] (the
## member's skill book asked for an aimed skill); Esc closes it. Null, with a toast, when the menu cannot open or the
## skill has no target to offer.
static func open_cast(ctx: DungeonContext, member_id: int, skill: SkillDef) -> OrdersMenu:
	var menu := open_for(ctx, member_id)
	if menu == null:
		return null
	if menu._who != member_id or not menu._open_cast_targets(skill):
		menu.close_menu()
		return null
	menu._cast_direct = true
	return menu


## The member the orders go to (0 = everyone).
func who() -> int:
	return _who


## True while the target page of Attack… shows.
func is_choosing_target() -> bool:
	return _page == PAGE_ATTACK


## Addition (MS6): the page shown: PAGE_ORDERS, PAGE_ATTACK, PAGE_SKILLS or PAGE_CAST.
func page() -> StringName:
	return _page


## The hostiles the target page lists, nearest first (tests); on the cast's target page, its targets.
func targets() -> Array[Entity]:
	return _targets


## Addition (MS6): the skills the skill page lists (tests).
func skills() -> Array[SkillDef]:
	return _skills


## Gives [param order] to the chosen member(s); Attack opens the target page, Go to (phase 3) closes the menu and asks
## for a cell in look mode (UI_DESIGN 13.18). Closes on success. Addition (MS6): Cast… opens the skill page.
func give(order: int) -> void:
	if order == CAST:
		_open_skills()
		return
	if order == Enums.CompanionOrder.ATTACK:
		_open_targets()
		return
	if order == Enums.CompanionOrder.GO_TO:
		_pick_cell()
		return
	_order(order, 0)


## Addition (MS6): on the skill page, chooses its [param index]th skill: a self skill is asked at once, an aimed one
## opens the cast's target page.
func choose_skill(index: int) -> void:
	if index < 0 or index >= _skills.size():
		return
	var skill := _skills[index]
	var member := _ctx.run.party.member_by_id(_who)
	var why := MemberSkills.reason(_ctx.run, member, skill)
	if not why.is_empty():
		_ctx.toast(why, &"danger")
		return
	if MemberSkills.kind_of(skill) == MemberSkills.KIND_SELF:
		_request(skill, null)
		return
	_open_cast_targets(skill)


## Addition (MS6): on the cast's target page, asks for the cast on its [param index]th target.
func cast_on(index: int) -> void:
	if index < 0 or index >= _targets.size() or _cast_skill == null:
		return
	_request(_cast_skill, _targets[index])


## Addition (MS6): drops the chosen member's waiting request (X on the skill page).
func cancel_request() -> void:
	var member := _ctx.run.party.member_by_id(_who)
	if member == null or not _ctx.run.party.orders.has_request(_who):
		return
	var reason := _ctx.run.cancel_request(_who)
	if not reason.is_empty():
		_ctx.toast(reason, &"danger")
		return
	_ctx.log_ui(MemberSkills.cancelled_line(member), &"info")
	_rebuild()


## Proposed: the menu's order rows, [order, label, key letter]: phase 1's four, and from phase 3 Go to… and Scout ahead
## in UI_DESIGN 13.11's order. Addition (MS6): Cast… after Attack….
func _rows() -> Array:
	if not _stances_on():
		return ROWS
	return [ROWS[0], ROWS[1], [Enums.CompanionOrder.GO_TO, "Go to…", "G"], ROWS[2], ROWS[3],
		[Enums.CompanionOrder.SCOUT, "Scout ahead", "S"], ROWS[4]]


# MS6: the member that may be asked to cast (one living guild member chosen, not the pet), or null.
func _caster() -> Entity:
	if _who == 0:
		return null
	var member := _ctx.run.party.member_by_id(_who)
	if member == null or not member.is_alive() or _ctx.run.party.is_pet(member):
		return null
	return member


# MS6: Cast…'s skill page: the chosen member's known skills that can be asked for, in its book's order.
func _open_skills() -> void:
	var member := _caster()
	if member == null:
		_ctx.toast("Choose who casts first: %s." % ("1" if _ctx.run.party.members.size() <= 1
				else "1-%d" % _ctx.run.party.members.size()), &"warning")
		return
	var record := _ctx.run.party.record_of(member)
	_skills.clear()
	for entry: Dictionary in MemberSkills.book(_ctx.run.party.archetype_of(member), member,
			record.level if record != null else 1):
		var skill := entry["skill"] as SkillDef
		if bool(entry["known"]) and MemberSkills.kind_of(skill) != MemberSkills.KIND_NONE:
			_skills.append(skill)
	if _skills.is_empty():
		_ctx.toast("%s has no skill to ask for." % member.member_name, &"warning")
		return
	_page = PAGE_SKILLS
	_selected = 0
	_rebuild()


# MS6: the cast's target page for [param skill]; false (with a toast) when it has nobody to offer.
func _open_cast_targets(skill: SkillDef) -> bool:
	var member := _caster()
	if member == null or skill == null:
		return false
	if MemberSkills.kind_of(skill) == MemberSkills.KIND_SELF:
		_request(skill, null)
		return true
	_targets = MemberSkills.targets(_ctx.run, member, skill)
	if _targets.is_empty():
		var allies := MemberSkills.kind_of(skill) == MemberSkills.KIND_ALLY
		_ctx.toast("Nobody to cast it on." if allies else "No enemy in view.", &"warning")
		return false
	_cast_skill = skill
	_page = PAGE_CAST
	_selected = 0
	_rebuild()
	return true


# MS5, MS8: asks the chosen member to cast [param skill] on [param target] (null for a self skill); logs and closes.
func _request(skill: SkillDef, target: Entity) -> void:
	var run := _ctx.run
	var member := run.party.member_by_id(_who)
	var reason := run.request_cast(_who, skill, target.id if target != null else 0)
	if not reason.is_empty():
		_ctx.toast(reason, &"danger")
		return
	_ctx.log_ui(MemberSkills.asked_line(run, member, skill, target), &"info")
	close_menu()


# Go to…: closes the menu and asks for an explored walkable cell in look mode; Enter or a click there orders it.
func _pick_cell() -> void:
	var ctx := _ctx
	var member_id := _who
	close_menu()
	if ctx.look == null:
		return
	ctx.look.begin_pick(func(cell: Vector2i) -> String:
		var reason := ctx.run.order(member_id, Enums.CompanionOrder.GO_TO, 0, cell)
		if reason.is_empty():
			ctx.log_ui(order_line(ctx.run, member_id, Enums.CompanionOrder.GO_TO), &"info")
		return reason)


## Orders the attack on the target page's [param index]th hostile.
func attack(index: int) -> void:
	if index < 0 or index >= _targets.size():
		return
	_order(Enums.CompanionOrder.ATTACK, _targets[index].id)


## Chooses who the orders go to: 0 = everyone, n = the member in slot n.
func choose_who(slot: int) -> void:
	var members := _ctx.run.party.members
	if slot == 0:
		_who = 0
	elif slot <= members.size() and members[slot - 1].is_alive():
		_who = members[slot - 1].id
	else:
		return
	_rebuild()


## Closes the menu.
func close_menu() -> void:
	if _closing:
		return
	_closing = true
	Overlay.pop_modal(self)
	closed.emit()
	queue_free()


## The keys of the menu (UI_DESIGN 13.11); true when used.
func handle_input(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	if key.keycode == KEY_ESCAPE or InputRouter.matches(key, &"cancel"):
		_back()
		return true
	var digit := _digit(key)
	match _page:
		PAGE_ATTACK:
			if digit >= 1:
				attack(digit - 1)
				return true
		PAGE_SKILLS:
			if digit >= 1:
				choose_skill(digit - 1)
				return true
			if key.keycode == KEY_X:
				cancel_request()
				return true
		PAGE_CAST:
			if digit >= 1:
				cast_on(digit - 1)
				return true
		_:
			if digit >= 0:
				choose_who(digit)
				return true
	if key.keycode == KEY_TAB and _page == PAGE_ORDERS and _stances_on():
		cycle_stance(-1 if key.shift_pressed else 1)
		return true
	if key.keycode == KEY_UP or key.keycode == KEY_DOWN or key.keycode == KEY_TAB:
		var count := _rows().size()
		if _page == PAGE_ATTACK or _page == PAGE_CAST:
			count = _targets.size()
		elif _page == PAGE_SKILLS:
			count = _skills.size()
		var step := -1 if key.keycode == KEY_UP or (key.keycode == KEY_TAB and key.shift_pressed) else 1
		_selected = wrapi(_selected + step, 0, maxi(1, count))
		_rebuild()
		return true
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		match _page:
			PAGE_ATTACK:
				attack(_selected)
			PAGE_SKILLS:
				choose_skill(_selected)
			PAGE_CAST:
				cast_on(_selected)
			_:
				give(int(_rows()[_selected][0]))
		return true
	if _page == PAGE_ORDERS:
		var letter := OS.get_keycode_string(key.keycode).to_upper()
		for row: Array in _rows():
			if str(row[2]) == letter:
				give(int(row[0]))
				return true
	return true


# Esc: a page goes back (the cast's target page to the skill page, unless the skill book opened it), the orders page
# closes the menu.
func _back() -> void:
	match _page:
		PAGE_CAST:
			if _cast_direct:
				close_menu()
				return
			_page = PAGE_SKILLS
			_selected = maxi(0, _skills.find(_cast_skill))
		PAGE_ATTACK, PAGE_SKILLS:
			_page = PAGE_ORDERS
			_selected = 0
		_:
			close_menu()
			return
	_rebuild()


func _input(event: InputEvent) -> void:
	if _closing or Overlay.top_modal() != self or not is_visible_in_tree():
		return
	var viewport := get_viewport()
	if event is InputEventKey and handle_input(event):
		viewport.set_input_as_handled()


## Proposed (UI_DESIGN 13.11, DECISIONS GU21; phase 3): moves the chosen member's stance (everyone's, from the first
## living member's) [param step] along Defensive, Aggressive, Passive (free), logs "Brannoc turns aggressive." or
## "Everyone turns passive." and keeps the menu open.
func cycle_stance(step: int) -> void:
	var run := _ctx.run
	var next := wrapi(current_stance() + step, 0, Enums.Stance.size())
	var reason := run.set_stance(_who, next)
	if not reason.is_empty():
		_ctx.toast(reason, &"danger")
		return
	var member := run.party.member_by_id(_who)
	_ctx.log_ui("%s turns %s." % [member.member_name if member != null else "Everyone", String(Enums.stance_key(next))],
			&"info")
	_rebuild()


## Proposed: the chosen member's stance (everyone: the first living member's; Enums.Stance).
func current_stance() -> int:
	var run := _ctx.run
	if _who != 0:
		return run.party.orders.stance_of(_who)
	for member: Entity in run.party.living():
		return run.party.orders.stance_of(member.id)
	return Enums.Stance.DEFENSIVE


# True when the guild has stances (phase 3).
func _stances_on() -> bool:
	var guild := _ctx.run.game.guild if _ctx.run.game != null else null
	return guild != null and guild.has_phase(3)


func _order(order: int, target_id: int) -> void:
	var run := _ctx.run
	var reason := run.order(_who, order, target_id)
	if not reason.is_empty():
		_ctx.toast(reason, &"danger")
		return
	_ctx.log_ui(order_line(run, _who, order, target_id), &"info")
	close_menu()


## The log line of an order (UI_DESIGN 13.1): "Brannoc holds.", "Everyone follows you.", "Sylla attacks the Gnoll.",
## "Brannoc regroups.".
static func order_line(run: RunSession, member_id: int, order: int, target_id: int = 0) -> String:
	var member := run.party.member_by_id(member_id) if run != null and run.party != null else null
	var who_text := member.member_name if member != null else "Everyone"
	var target := run.registry.get_entity(target_id) if run != null and run.registry != null else null
	match order:
		Enums.CompanionOrder.HOLD:
			return "%s holds." % who_text
		Enums.CompanionOrder.ATTACK:
			return "%s attacks %s." % [who_text, CombatText.the_name(target, run)]
		Enums.CompanionOrder.REGROUP:
			return "%s regroups." % who_text
		Enums.CompanionOrder.GO_TO:
			return "%s goes there." % who_text
		Enums.CompanionOrder.SCOUT:
			return "%s scouts ahead." % who_text
	return "%s follows you." % who_text


func _digit(key: InputEventKey) -> int:
	if key.keycode >= KEY_0 and key.keycode <= KEY_9:
		return key.keycode - KEY_0
	if key.keycode >= KEY_KP_0 and key.keycode <= KEY_KP_9:
		return key.keycode - KEY_KP_0
	return -1


func _open_targets() -> void:
	_targets = _visible_hostiles()
	if _targets.is_empty():
		_ctx.toast("No enemy in view to attack.", &"warning")
		return
	_page = PAGE_ATTACK
	_selected = 0
	_rebuild()


func _visible_hostiles() -> Array[Entity]:
	var out: Array[Entity] = []
	var run := _ctx.run
	var hero := run.player
	if hero == null or run.current_floor == null:
		return out
	for e: Entity in run.registry.live():
		if e.is_combatant() and hero.is_hostile_to(e) and run.current_floor.is_visible(e.cell) \
				and not e.lurking:
			out.append(e)
	out.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Dir8.chebyshev(a.cell, hero.cell)
		var db := Dir8.chebyshev(b.cell, hero.cell)
		return da < db or (da == db and a.id < b.id))
	return out


func _build() -> void:
	add_theme_constant_override(&"separation", EXPLAINER_GAP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"MenuPanel"
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override(&"separation", 0)
	_panel.add_child(_column)
	_explainer = PanelContainer.new()
	_explainer.theme_type_variation = &"TipPanel"
	_explainer.custom_minimum_size = Vector2(WIDTH, 0)
	add_child(_explainer)
	_explain_column = VBoxContainer.new()
	_explain_column.add_theme_constant_override(&"separation", 2)
	_explainer.add_child(_explain_column)
	_rebuild()


func _place() -> void:
	var map := _ctx.map_area_rect()
	var top := TOP_COMPACT if _ctx.canvas_size().y < 500.0 else TOP
	position = Vector2(map.end.x - WIDTH - RIGHT_GAP, map.position.y + top)
	size = get_combined_minimum_size()


func _rebuild() -> void:
	for child: Node in _column.get_children():
		child.queue_free()
	for child: Node in _explain_column.get_children():
		child.queue_free()
	_row_buttons.clear()
	var header := HBoxContainer.new()
	var title := "ORDERS"
	match _page:
		PAGE_ATTACK:
			title = "ATTACK · WHO?"
		PAGE_SKILLS:
			title = "CAST · WHICH SKILL?"
		PAGE_CAST:
			title = "%s · ON WHOM?" % SkillText.skill_name(_cast_skill).to_upper()
	var title_label := MenuScreen.make_label(title, &"MicroBoldLabel")
	title_label.clip_text = true
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	header.add_child(MenuScreen.make_label("FREE · NO TURN", &"MicroLabel"))
	_column.add_child(header)
	match _page:
		PAGE_ATTACK:
			_build_targets()
		PAGE_SKILLS:
			_build_skill_rows()
		PAGE_CAST:
			_build_cast_targets()
		_:
			_build_orders()
	_column.add_child(HSeparator.new())
	var footer := "0-%d WHO · LETTER ORDER%s · ESC CLOSE" % [_ctx.run.party.members.size(),
			" · TAB STANCE" if _stances_on() else ""]
	match _page:
		PAGE_ATTACK:
			footer = "1-9 ENEMY · ENTER ORDER · ESC BACK"
		PAGE_SKILLS:
			var cancel := " · X CANCEL REQUEST" if _ctx.run.party.orders.has_request(_who) else ""
			footer = "1-9 SKILL · ENTER CHOOSE%s · ESC BACK" % cancel
		PAGE_CAST:
			footer = "1-9 TARGET · ENTER ASK · ESC %s" % ("CLOSE" if _cast_direct else "BACK")
	var footer_label := MenuScreen.make_label(footer, &"MicroLabel")
	footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer_label.custom_minimum_size = Vector2(WIDTH - 8, 0)
	_column.add_child(footer_label)
	_build_explainer()
	if is_inside_tree():
		size = get_combined_minimum_size()


func _build_orders() -> void:
	var who_row := HBoxContainer.new()
	who_row.add_theme_constant_override(&"separation", 2)
	who_row.add_child(_who_button(0, "[0] All", _who == 0))
	var members := _ctx.run.party.members
	for i: int in members.size():
		var member := members[i]
		var cell := _who_button(i + 1, "[%d] %s" % [i + 1, member.member_name], _who == member.id)
		cell.disabled = not member.is_alive()
		who_row.add_child(cell)
	_column.add_child(who_row)
	_column.add_child(HSeparator.new())
	var current := _ctx.run.party.orders.order_of(_who) if _who != 0 else -1
	for i: int in _rows().size():
		var row: Array = _rows()[i]
		var marker := "» " if int(row[0]) == current else ""
		var hint := "CURRENT" if not marker.is_empty() else ""
		if int(row[0]) == CAST:
			# MS6: the waiting request's skill, or who must be chosen first.
			var asked := _ctx.run.party.orders.request_of(_who).get("skill") as SkillDef if _who != 0 else null
			hint = SkillText.skill_name(asked).to_upper() if asked != null else ("PICK WHO" if _caster() == null
					else "")
		var button := _row(marker + str(row[1]), str(row[2]), i == _selected, hint)
		var order := int(row[0])
		button.pressed.connect(func() -> void: give(order))
		_column.add_child(button)
	if _stances_on():
		_column.add_child(HSeparator.new())
		var stance_name := String(Enums.stance_key(current_stance())).capitalize()
		var stance := _row("Stance", "Tab", false, "‹ %s ›" % stance_name)
		stance.pressed.connect(func() -> void: cycle_stance(1))
		_column.add_child(stance)


func _build_targets() -> void:
	var hero := _ctx.run.player
	for i: int in _targets.size():
		var target := _targets[i]
		var gap := Dir8.chebyshev(target.cell, hero.cell)
		var key_text := str(i + 1) if i < 9 else ""
		var button := _row(target.display_name(), key_text, i == _selected, UiFormat.count_noun(gap, "cell"))
		var index := i
		button.pressed.connect(func() -> void: attack(index))
		_column.add_child(button)


# MS6: the skill page's rows: icon, name, state chip and digit; a skill that cannot be asked now is disabled.
func _build_skill_rows() -> void:
	var member := _caster()
	var asked := _ctx.run.party.orders.request_of(_who).get("skill") as SkillDef
	for i: int in _skills.size():
		var skill := _skills[i]
		var why := MemberSkills.reason(_ctx.run, member, skill)
		var chip := SkillTooltips.state_chip(skill, _ctx.run, member)
		var hint := "ASKED" if skill == asked else str(chip["text"])
		var button := _row(SkillText.skill_name(skill), str(i + 1) if i < 9 else "", i == _selected, hint)
		button.icon = skill.icon
		button.custom_minimum_size.y = SKILL_ROW_HEIGHT
		button.disabled = not why.is_empty()
		var index := i
		button.pressed.connect(func() -> void: choose_skill(index))
		_column.add_child(button)


# MS6: the cast's target page: allies with their health, or enemies with their distance from the member; a target the
# core would refuse now (an ally at full health for a heal) is disabled with the reason's word.
func _build_cast_targets() -> void:
	var member := _caster()
	var allies := MemberSkills.kind_of(_cast_skill) == MemberSkills.KIND_ALLY
	for i: int in _targets.size():
		var target := _targets[i]
		var why := MemberSkills.request_reason(_ctx.run, member, _cast_skill, target)
		var hint := ""
		if not why.is_empty():
			hint = SkillTooltips.blocked_word(why)
		elif allies:
			hint = UiFormat.pair(target.stats.hp.current, target.stats.hp.maximum(), true) + " HP" \
					if target.stats != null else ""
		else:
			hint = UiFormat.count_noun(Dir8.chebyshev(target.cell, member.cell), "cell")
		var label := "You" if target == _ctx.run.player else (target.member_name if not target.member_name.is_empty()
				else target.display_name())
		var button := _row(label, str(i + 1) if i < 9 else "", i == _selected, hint)
		button.disabled = not why.is_empty()
		var index := i
		button.pressed.connect(func() -> void: cast_on(index))
		_column.add_child(button)


func _who_button(slot: int, text: String, chosen: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"OrderWhoCell"
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.text = text
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_pressed_no_signal(chosen)
	button.pressed.connect(func() -> void: choose_who(slot))
	return button


func _row(text: String, key_text: String, selected: bool, hint: String) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"MenuRowSelected" if selected else &"MenuRow"
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = text
	button.custom_minimum_size = Vector2(WIDTH - 8, 19)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var right := HBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override(&"separation", 4)
	if not hint.is_empty():
		var hint_label := MenuScreen.make_label(hint, &"MicroLabel")
		hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.add_child(hint_label)
	if not key_text.is_empty():
		var cap := KeyCap.new(key_text)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.add_child(cap)
	button.add_child(right)
	right.offset_left = -120
	right.offset_right = -6
	_row_buttons.append(button)
	return button


func _build_explainer() -> void:
	var member := _ctx.run.party.member_by_id(_who)
	var who_text := member.member_name.to_upper() if member != null else "EVERYONE"
	if _page == PAGE_SKILLS or _page == PAGE_CAST:
		_build_cast_explainer(member, who_text)
		return
	if _page == PAGE_ATTACK:
		var target := _targets[_selected] if _selected < _targets.size() else null
		_explain_column.add_child(MenuScreen.make_label("Attack", &"HeadingLabel"))
		_explain_column.add_child(MenuScreen.make_label("ORDER · %s · %s" % [who_text,
				target.display_name().to_upper() if target != null else ""], &"MicroLabel"))
		_explain_column.add_child(_wrapped(str(EXPLAINS[Enums.CompanionOrder.ATTACK][0])))
		_explain_column.add_child(_wrapped(str(EXPLAINS[Enums.CompanionOrder.ATTACK][1]), &"MutedLabel"))
		return
	var row: Array = _rows()[_selected]
	var order := int(row[0])
	_explain_column.add_child(MenuScreen.make_label(str(row[1]).trim_suffix("…"), &"HeadingLabel"))
	var tail := " · THEN PICK A TARGET" if order == Enums.CompanionOrder.ATTACK else (" · THEN PICK A CELL"
			if order == Enums.CompanionOrder.GO_TO else (" · THEN PICK A SKILL" if order == CAST else ""))
	if order == CAST and member == null:
		# MS6: Cast… needs one member.
		tail = " · PICK 1-%d FIRST" % _ctx.run.party.members.size()
	_explain_column.add_child(MenuScreen.make_label("ORDER · %s%s" % [who_text, tail], &"MicroLabel"))
	_explain_column.add_child(_wrapped(str(EXPLAINS[order][0])))
	_explain_column.add_child(_wrapped(str(EXPLAINS[order][1]), &"MutedLabel"))


# MS6: the explainer of the skill page (the selected skill) and of the cast's target page (the skill and the target):
# what it does, when the member casts it on its own, or why it cannot be asked now.
func _build_cast_explainer(member: Entity, who_text: String) -> void:
	var skill := _cast_skill
	if _page == PAGE_SKILLS:
		skill = _skills[_selected] if _selected < _skills.size() else null
	if skill == null or member == null:
		return
	_explain_column.add_child(MenuScreen.make_label(SkillText.skill_name(skill), &"HeadingLabel"))
	var tail := ""
	if _page == PAGE_CAST:
		var target := _targets[_selected] if _selected < _targets.size() else null
		tail = " · " + MemberSkills.name_of(_ctx.run, target).to_upper() if target != null else ""
	elif MemberSkills.kind_of(skill) != MemberSkills.KIND_SELF:
		tail = " · THEN PICK A TARGET"
	_explain_column.add_child(MenuScreen.make_label("CAST · %s%s" % [who_text, tail], &"MicroLabel"))
	var why := MemberSkills.reason(_ctx.run, member, skill)
	if _page == PAGE_CAST and why.is_empty() and _selected < _targets.size():
		why = MemberSkills.request_reason(_ctx.run, member, skill, _targets[_selected])
	if not why.is_empty():
		_explain_column.add_child(_wrapped(why, &"DangerLabel"))
	elif not skill.description.is_empty():
		_explain_column.add_child(_wrapped(skill.description))
	var record := _ctx.run.party.record_of(member)
	var usage := MemberSkills.usage_line(_ctx.run.party.archetype_of(member), skill)
	if not usage.is_empty() and record != null:
		_explain_column.add_child(_wrapped("On its own: " + usage, &"MutedLabel"))
	_explain_column.add_child(_wrapped(str(EXPLAINS[CAST][1]), &"MutedLabel"))


func _wrapped(text: String, variation: StringName = &"BodyLabel") -> Label:
	var label := MenuScreen.make_label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 16, 0)
	return label
