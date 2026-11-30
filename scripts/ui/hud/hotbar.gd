class_name Hotbar
extends Control
## Sidebar rows S13-S14 (DECISIONS U4, S8, G3, G11; UI_DESIGN 3.5, 6.6, 7.1, 7.11): nine HotbarSlot SlotViews and the
## Wait button bound to the HotbarModel, with key labels, cooldown sweep and turns, mana affordability and the Blocked,
## Unavailable, Queued, Active, New and Rejected states. A press goes through PlayerInput's gate (request_skill,
## request_item), so digits and clicks behave alike; drags bind, swap and remove bindings (free). Each slot's 4.23 menu
## (right click, or [method open_slot_menu] / the hotbar menu [method open_bar_menu] from a key) is the keyboard's way to
## remove a binding no window lists, such as an item with no copy left (DECISIONS U1, G25).
##
## Layout: the block is 224×86 at sidebar-local (8, 180); slots 1-5 at (46k, 0), slots 6-9 at (46k, 46) and the Wait
## button at (184, 46), all 40×40. Cooldowns count the round the screen shows (the replayed one, [method set_round]),
## so the numbers change when the round's replay ends, not before (UI_DESIGN 3.5, skills status). A binding is removed
## only when its drag is released over no target or on the world drop zone, never on a cancel or a refusing slot
## (M4 review R1).
## Addition (milestone 21 step 1; UI_DESIGN 33.2): a slot used by its key or a click knocks its icon 2 px down
## (SlotView.knock_icon); a cooldown's end hops it with the ready ping (SlotView.ready_ping).

## Proposed: Slot [param index] was hovered or left: the sidebar caption, the MP cost ghost and Targeting's hover
## preview (7.11) follow it.
signal slot_hovered(index: int, inside: bool)

## Proposed addition: The side of a slot and of the Wait button.
const SLOT_SIZE := 40
## Proposed addition: The distance between two slot columns (40 + a 6-px gap).
const SLOT_PITCH := 46
## Proposed addition: The y of the second row.
const ROW_TWO_Y := 46
## Proposed addition: Where the Wait button sits in the block (canvas x0 + 192, y 226).
const WAIT_POSITION := Vector2(184, 46)
## Addition: the 4.23 hint of a menu entry that takes a turn.
const HINT_TURN := "1 TURN"
## Addition: the 4.23 hint of a free menu entry.
const HINT_FREE := "FREE"
## Addition: the hint of a slot whose item binding has no copy left (G25: the binding stays, Unavailable).
const HINT_NONE_LEFT := "NONE LEFT"
## Addition: the hint of a slot whose skill the hero no longer has (O2: the binding stays, Unavailable).
const HINT_UNAVAILABLE := "UNAVAILABLE"

var _ctx: DungeonContext = null
var _slots: Array[SlotView] = []
var _wait: Button
var _round: int = -1
var _cooling := PackedInt32Array()
var _active_index: int = -1
var _queued_index: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_cooling.resize(HotbarModel.SLOT_COUNT)
	for i in HotbarModel.SLOT_COUNT:
		var slot := SlotView.new(&"HotbarSlot")
		slot.name = "Slot%d" % (i + 1)
		slot.position = Vector2(SLOT_PITCH * (i % 5), 0 if i < 5 else ROW_TWO_Y)
		slot.size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.slot_index = i
		slot.accepts_drops = true
		slot.drop_filter = _drop_filter
		slot.tooltip_provider = _slot_tip.bind(i)
		slot.clicked.connect(_on_clicked.bind(i))
		slot.context_requested.connect(_on_context.bind(i))
		slot.hovered.connect(_on_hovered.bind(i))
		slot.dropped.connect(_on_dropped.bind(i))
		slot.drop_refused.connect(_on_drop_refused)
		slot.drag_ended.connect(_on_drag_ended)
		add_child(slot)
		_slots.append(slot)
	_wait = Button.new()
	_wait.name = "Wait"
	_wait.text = "WAIT"
	_wait.theme_type_variation = &"HotbarWaitButton"
	_wait.focus_mode = Control.FOCUS_NONE
	_wait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wait.position = WAIT_POSITION
	_wait.size = Vector2(SLOT_SIZE, SLOT_SIZE)
	_wait.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	_wait.pressed.connect(_on_wait_pressed)
	_wait.gui_input.connect(_on_wait_input)
	add_child(_wait)


## Proposed: Binds the slots to ctx.hotbar and the run.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx != null and ctx.hotbar != null and not ctx.hotbar.changed.is_connected(refresh):
		ctx.hotbar.changed.connect(refresh)
	HudHover.attach(_wait, _wait_tip)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	refresh()


## Proposed: Refreshes every slot (icons, counts, cooldowns, affordability, states); a slot's tooltip that shows is
## rebuilt in place (5.4: never stale).
func refresh() -> void:
	for i in _slots.size():
		_refresh_slot(i)
		_slots[i].refresh_tooltip()


## Proposed addition: The round whose cooldowns the slots show (the HUD passes the replayed round; -1 = the run's).
func set_round(round_index: int) -> void:
	_round = round_index


## Proposed: Casts or uses slot [param index] (0-8) as its digit does: PlayerInput.request_skill or request_item with
## the slot as the source (it shakes on a refusal and shows Queued while buffered). WorldInput calls it for hotbar_1 to
## hotbar_9. An empty slot or an item with no copy left is refused here with its reason.
func activate(index: int) -> void:
	var slot := slot_control(index)
	if slot == null or _ctx == null or _ctx.run == null or _ctx.hotbar == null:
		return
	var model := _ctx.hotbar
	if model.is_empty(index):
		_reject("Slot %d is empty." % (index + 1), slot)
		return
	var skill := model.skill_at(index, _ctx.run)
	if skill != null:
		# Milestone 21 step 1 (UI_DESIGN 33.2): a slot used by its key or a click knocks its icon 2 px down.
		slot.knock_icon()
		if _ctx.input != null:
			_ctx.input.request_skill(skill, slot)
		return
	var def := model.item_at(index, _ctx.run)
	if def == null:
		_reject("Slot %d is empty." % (index + 1), slot)
		return
	var uid := model.stack_uid_at(index, _ctx.run)
	if uid == 0:
		_reject("You have no %s left." % CombatText.def_name(def), slot)
		return
	slot.knock_icon()
	if _ctx.input != null:
		_ctx.input.request_item(uid, slot)


## Proposed: The SlotView of slot [param index] (a rejection source; Targeting's quick cast), or null.
func slot_control(index: int) -> SlotView:
	if index < 0 or index >= _slots.size():
		return null
	return _slots[index]


## Proposed: The Wait button (S14).
func wait_control() -> Control:
	return _wait


## Proposed: The slot bound to [param skill], or -1 (Targeting's quick cast, the Active state).
func index_of_skill(skill: SkillDef) -> int:
	if skill == null or _ctx == null or _ctx.hotbar == null:
		return -1
	return _ctx.hotbar.index_of(HotbarModel.KIND_SKILL, String(skill.id))


## Proposed addition: The slot bound to the item of the bag stack [param stack_uid], or -1.
func index_of_stack(stack_uid: int) -> int:
	if stack_uid == 0 or _ctx == null or _ctx.hotbar == null or _ctx.run == null or _ctx.run.player == null:
		return -1
	var bag := _ctx.run.player.inventory
	var stack := bag.stack_at(bag.find_uid(stack_uid)) if bag != null else null
	if stack == null or stack.def == null:
		return -1
	return _ctx.hotbar.index_of(HotbarModel.KIND_ITEM, String(stack.def.id))


## Proposed addition: The Active state (7.1 step 4) on the slot of [param skill] or of the item [param stack_uid]
## being aimed; null and 0 clear it.
func set_active(skill: SkillDef, stack_uid: int = 0) -> void:
	_active_index = index_of_stack(stack_uid) if stack_uid != 0 else index_of_skill(skill)
	for i in _slots.size():
		_slots[i].active = i == _active_index


## Proposed addition: The Queued state on [param source] when it is one of the slots (PlayerInput.buffer_changed);
## any other source clears it.
func set_queued_source(source: Control) -> void:
	_queued_index = _slots.find(source as SlotView) if source is SlotView else -1
	for i in _slots.size():
		_slots[i].queued = i == _queued_index


## Proposed addition: The New sparkle on slot [param index] (an auto-placed skill).
func sparkle(index: int) -> void:
	var slot := slot_control(index)
	if slot != null:
		slot.sparkle()


## Proposed addition: The caption S15 of slot [param index]: [code]{text, dim}[/code] ("1 · Fireball · 5 MP · CD 2 ·
## R6", "9 · Health Potion ×2 · heals 15 HP"; an empty slot is dim).
func caption_for(index: int) -> Dictionary:
	var key := key_text(index)
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null or _ctx.hotbar.is_empty(index):
		return {"text": "%s%sempty%sdrag a skill or item here" % [key, UiFormat.SEPARATOR, UiFormat.SEPARATOR],
				"dim": true}
	var run := _ctx.run
	var skill := _ctx.hotbar.skill_at(index, run)
	if skill != null:
		var line := SkillTooltips.caption(skill, run, key)
		if line.is_empty():
			line = skill_caption(skill, key, run)
		return {"text": line, "dim": not _skill_available(skill)}
	var def := _ctx.hotbar.item_at(index, run)
	if def == null:
		return {"text": key, "dim": true}
	var count := _ctx.hotbar.item_count_at(index, run)
	var parts := PackedStringArray([key, UiFormat.with_count(CombatText.def_name(def), count)])
	parts.append(item_use_text(def) if count > 0 else "none left")
	return {"text": UiFormat.join(parts), "dim": count <= 0}


## Proposed addition: The key label of slot [param index] (the live binding of hotbar_1..9).
func key_text(index: int) -> String:
	var text := UiFormat.action_text(StringName("hotbar_%d" % (index + 1)))
	return text if not text.is_empty() else str(index + 1)


## Proposed addition: The caption of a skill when M14 gives none: "1 · Fireball · 5 MP · CD 2 · R6".
static func skill_caption(skill: SkillDef, key: String, run: RunSession) -> String:
	var parts := PackedStringArray([key, CombatText.def_name(skill)])
	if skill.mana_cost > 0:
		parts.append("%d MP" % skill.mana_cost)
	if skill.cooldown_turns > 0:
		parts.append("CD %d" % skill.cooldown_turns)
	var first := TargetResolver.step_of(skill, 0)
	if first != null and first.mode != Enums.TargetMode.SELF:
		parts.append("R%d" % first.max_range)
	if run != null and run.player != null and run.player.skills != null and not run.player.skills.is_available(skill):
		parts.append("unavailable")
	return UiFormat.join(parts)


## Proposed addition: The pre-check of [param skill] as the slot shows it (UI_DESIGN 3.5 Blocked): RunQueries.skill_ready
## (availability, mana, cooldown; an aimed skill's aim is checked while targeting), then a self skill validated whole on
## the hero's cell (a heal at full health is refused, G12). "" = ready. It is M14's SkillTooltips.precheck, the rule of
## the Skills tab's chips and menu, so the slot's Blocked state and the tab's FULL HEALTH / BLOCKED chip never differ.
static func skill_check(run: RunSession, skill: SkillDef) -> String:
	if run == null or run.queries == null or run.player == null or skill == null:
		return ""
	return SkillTooltips.precheck(skill, run)


## Addition: The 4.23 menu of slot [param index]: the use entry (Cast, or the item's verb: Drink, Read, Apply...; 1
## TURN, the default) · Remove from hotbar (FREE) · Open skills (FREE); an empty slot offers Open skills · Open bag. The
## use entry is disabled when the slot's pre-check refuses it, with the short reason as its hint, as in the Skills and
## Bag menus ("UNAVAILABLE" for a lost skill, "NONE LEFT" for an item binding with no copy left (G25), "FULL HEALTH",
## "NO MANA"...), so a menu opened from the keyboard starts on "Remove from hotbar" there. With [param by_key] the
## Character window it opens takes the keyboard (6.1).
func slot_menu_entries(index: int, by_key: bool = false) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null or index < 0 or index >= HotbarModel.SLOT_COUNT:
		return entries
	var model := _ctx.hotbar
	if not model.is_empty(index):
		entries.append(_use_entry(index))
		entries.append({"text": "Remove from hotbar", "hint": HINT_FREE, "callback": model.clear_slot.bind(index)})
	entries.append({"text": "Open skills", "hint": HINT_FREE, "callback": _open_tab.bind(&"skills", by_key)})
	if model.is_empty(index):
		entries.append({"text": "Open bag", "hint": HINT_FREE, "callback": _open_tab.bind(&"bag", by_key)})
	return entries


## Addition: Opens the 4.23 menu of slot [param index] under the slot (UI_DESIGN 4.23; DECISIONS U1: the keyboard's way
## to "Remove from hotbar" for a binding no window lists, such as an item with no copy left, G25). [param by_key] (a key
## opener) starts on the default entry so Enter runs it, and the windows it opens take the keyboard. False when nothing
## opened (no run, a modal on top).
func open_slot_menu(index: int, by_key: bool = true) -> bool:
	var slot := slot_control(index)
	if slot == null or _ctx == null or _ctx.run == null or _ctx.hotbar == null or not slot.is_inside_tree() \
			or Overlay.has_modal():
		return false
	var at := (slot.get_global_transform_with_canvas() * Vector2(0.0, SLOT_SIZE)).round()
	Overlay.context_menu(at, slot_menu_entries(index, by_key), self, by_key)
	return Overlay.is_context_menu_open()


## Addition: The hotbar menu: one entry per slot ("1 · Fireball", "9 · Health Potion" with the hint NONE LEFT, "5 ·
## empty"; the live key of hotbar_N), each opening that slot's 4.23 menu ([method slot_menu_entries]) as a submenu
## (Right or Enter).
func bar_menu_entries(by_key: bool = false) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null:
		return entries
	for i in HotbarModel.SLOT_COUNT:
		entries.append({"text": UiFormat.join(PackedStringArray([key_text(i), _slot_name(i)])),
				"hint": slot_state_hint(i), "submenu": slot_menu_entries(i, by_key)})
	return entries


## Addition: Opens the hotbar menu ([method bar_menu_entries]) under the hotbar block: a keyboard path to every slot's
## menu without the mouse (DECISIONS U1; for M15 to bind to a world key). [param by_key] starts on slot 1. False when
## nothing opened (no run, a modal on top).
func open_bar_menu(by_key: bool = true) -> bool:
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null or not is_inside_tree() or Overlay.has_modal():
		return false
	var at := (get_global_transform_with_canvas() * Vector2(0.0, ROW_TWO_Y + SLOT_SIZE)).round()
	Overlay.context_menu(at, bar_menu_entries(by_key), self, by_key)
	return Overlay.is_context_menu_open()


## Addition: The state hint of slot [param index] in the hotbar menu: [constant HINT_UNAVAILABLE] for a skill the hero
## no longer has, [constant HINT_NONE_LEFT] for an item binding with no copy left, else "".
func slot_state_hint(index: int) -> String:
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null or _ctx.hotbar.is_empty(index):
		return ""
	var skill := _ctx.hotbar.skill_at(index, _ctx.run)
	if skill != null:
		return "" if _skill_available(skill) else HINT_UNAVAILABLE
	if _ctx.hotbar.item_at(index, _ctx.run) != null and _item_exhausted(index):
		return HINT_NONE_LEFT
	return ""


## Proposed addition: What using [param def] does, for the caption: "heals 15 HP", "casts Fireball · 5 MP",
## "teaches Heal", "refunds your points".
static func item_use_text(def: ItemDef) -> String:
	var skill := ItemUse.use_skill_of(def)
	match ItemUse.kind_of(def):
		Enums.ItemUseKind.CAST_SELF, Enums.ItemUseKind.EAT:
			if skill != null and ItemUse.is_pure_self_heal(skill):
				return "heals %s" % ItemUse.heal_text(skill)
			return "casts %s" % CombatText.def_name(skill)
		Enums.ItemUseKind.CAST_AIMED:
			var cost := ItemUse.mana_cost_of(def)
			var text := "casts %s" % CombatText.def_name(skill)
			return text + (UiFormat.SEPARATOR + "%d MP" % cost if cost > 0 else "")
		Enums.ItemUseKind.LEARN:
			var teaches := def.facet(TeachesSkillFacet) as TeachesSkillFacet
			return "teaches %s" % CombatText.def_name(teaches.skill) if teaches != null else ""
		Enums.ItemUseKind.RESPEC:
			return "refunds your points"
	return ""


func _refresh_slot(index: int) -> void:
	var slot := _slots[index]
	slot.key_text = key_text(index)
	slot.unavailable = false
	slot.blocked = false
	slot.no_mana = false
	slot.cooldown_turns = 0
	slot.cooldown_fraction = 0.0
	slot.rarity_pips = 0
	slot.rarity_color = Color(0, 0, 0, 0)
	slot.active = index == _active_index
	slot.queued = index == _queued_index
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null or _ctx.hotbar.is_empty(index):
		slot.clear_item()
		slot.drag_kind = &""
		_cooling[index] = 0
		return
	var run := _ctx.run
	var skill := _ctx.hotbar.skill_at(index, run)
	if skill != null:
		_show_skill(slot, index, skill)
		return
	var def := _ctx.hotbar.item_at(index, run)
	if def != null:
		_show_item(slot, def, index)
		return
	slot.clear_item()
	slot.drag_kind = &""


func _show_skill(slot: SlotView, index: int, skill: SkillDef) -> void:
	var run := _ctx.run
	var hero := run.player
	slot.item_icon = skill.icon
	slot.item_def = skill
	slot.item_uid = 0
	slot.count = 0
	slot.drag_kind = SlotPayload.KIND_HOTBAR
	slot.cost_text = str(skill.mana_cost) if skill.mana_cost > 0 else ""
	if not _skill_available(skill):
		slot.unavailable = true
		_cooling[index] = 0
		return
	var left := hero.skills.cooldown_left(skill, _shown_round())
	slot.cooldown_turns = left
	slot.cooldown_fraction = float(left) / float(maxi(maxi(skill.cooldown_turns, left), 1)) if left > 0 else 0.0
	slot.no_mana = hero.stats != null and hero.stats.mana.current < float(skill.mana_cost)
	if left == 0 and not slot.no_mana and run.queries != null and hero.is_alive():
		slot.blocked = not skill_check(run, skill).is_empty()
	if _cooling[index] > 0 and left == 0:
		slot.ready_ping()
	_cooling[index] = left


func _show_item(slot: SlotView, def: ItemDef, index: int) -> void:
	var run := _ctx.run
	slot.item_icon = def.icon if def.icon != null else def.world_texture
	slot.item_def = def
	slot.drag_kind = SlotPayload.KIND_HOTBAR
	_cooling[index] = 0
	var count := _ctx.hotbar.item_count_at(index, run)
	var uid := _ctx.hotbar.stack_uid_at(index, run)
	slot.item_uid = uid
	slot.count = count
	var cost := ItemUse.mana_cost_of(def)
	slot.cost_text = str(cost) if cost > 0 else ""
	if bool(Settings.get_value(Settings.RARITY_PIPS)):
		slot.rarity_pips = int(def.rarity) + 1
		if run.game != null and run.game.rarity != null:
			slot.rarity_color = run.game.rarity.color_for(def.rarity)
	if count <= 0 or uid == 0:
		slot.unavailable = true
		return
	if run.queries == null:
		return
	var reason: String = run.queries.item_check(uid).get("reason", "")
	if reason.is_empty():
		return
	var hero := run.player
	if cost > 0 and hero != null and hero.stats != null and hero.stats.mana.current < float(cost):
		slot.no_mana = true
	elif hero != null and hero.is_alive():
		slot.blocked = true


func _skill_available(skill: SkillDef) -> bool:
	var hero: Entity = _ctx.run.player if _ctx != null and _ctx.run != null else null
	return hero != null and hero.skills != null and hero.skills.is_available(skill)


func _shown_round() -> int:
	if _round >= 0:
		return _round
	return _ctx.run.turns.round_index if _ctx.run.turns != null else 0


func _reject(reason: String, source: Control) -> void:
	if _ctx != null:
		_ctx.reject(reason, source)


func _slot_tip(index: int) -> TooltipContent:
	if _ctx == null or _ctx.run == null or _ctx.hotbar == null:
		return null
	var run := _ctx.run
	var model := _ctx.hotbar
	var content: TooltipContent = null
	var key := key_text(index)
	if model.is_empty(index):
		content = HudTooltips.build(HudTooltips.ELEMENT_EMPTY_SLOT, _ctx, index)
	else:
		var skill := model.skill_at(index, run)
		var def := model.item_at(index, run)
		if skill != null and not _skill_available(skill):
			content = HudTooltips.build(HudTooltips.ELEMENT_UNAVAILABLE_SLOT, _ctx, index)
		elif skill != null:
			content = SkillTooltips.build(skill, run, SkillTooltips.CONTEXT_HOTBAR, null, key)
		elif def != null and model.item_count_at(index, run) <= 0:
			content = HudTooltips.build(HudTooltips.ELEMENT_UNAVAILABLE_SLOT, _ctx, index)
		elif def != null:
			content = ItemTooltips.build(def, run, model.item_count_at(index, run), ItemTooltips.CONTEXT_HOTBAR,
					model.stack_uid_at(index, run), key)
		if content == null or content.is_empty():
			var caption: Dictionary = caption_for(index)
			var title := CombatText.def_name(skill) if skill != null else CombatText.def_name(def)
			content = TooltipContent.new().titled(title).section().row(str(caption["text"]))
	if content == null:
		return null
	return content.placed(TooltipContent.Placement.HOTBAR, HudTooltips.sidebar_frame(_ctx))


func _wait_tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_WAIT, _ctx)


func _drop_filter(payload: SlotPayload, _target: SlotView) -> String:
	match payload.kind:
		SlotPayload.KIND_HOTBAR:
			return ""
		SlotPayload.KIND_SKILL:
			if payload.def is SkillDef and HotbarModel.is_bindable_skill(payload.def as SkillDef):
				return ""
			return "Basic attacks are bump and click actions: they need no slot."
		SlotPayload.KIND_BAG:
			if payload.def is ItemDef and HotbarModel.is_bindable_item(payload.def as ItemDef):
				return ""
			return HotbarModel.NOT_BINDABLE_REASON
		SlotPayload.KIND_EQUIP:
			return "Take it off first."
		SlotPayload.KIND_STASH:
			return "Take it into your bag first."
	return "That doesn't go there."


func _on_clicked(_shift_held: bool, index: int) -> void:
	activate(index)


func _on_context(at: Vector2, index: int) -> void:
	if _ctx == null or _ctx.hotbar == null:
		return
	Overlay.context_menu(at, slot_menu_entries(index, false), self)


# The use entry of a bound slot's menu: Cast or the item's verb, 1 TURN, disabled with the short reason when the
# pre-check refuses it (the Skills-row and Bag menus' rule).
func _use_entry(index: int) -> Dictionary:
	var run := _ctx.run
	var skill := _ctx.hotbar.skill_at(index, run)
	var def := _ctx.hotbar.item_at(index, run)
	var verb := "Cast"
	var hint := HINT_TURN
	var reason := ""
	if skill != null:
		reason = skill_check(run, skill)
		if not _skill_available(skill):
			hint = HINT_UNAVAILABLE
		elif not reason.is_empty():
			hint = ItemCommands.short_hint(reason)
	elif def != null:
		verb = ItemUse.verb(def)
		if verb.is_empty():
			verb = "Use"
		if _item_exhausted(index):
			reason = "You have no %s left." % CombatText.def_name(def)
			hint = HINT_NONE_LEFT
		elif run != null and run.queries != null:
			reason = str(run.queries.item_check(_ctx.hotbar.stack_uid_at(index, run)).get("reason", ""))
			if not reason.is_empty():
				hint = ItemCommands.short_hint(reason)
	else:
		reason = "Slot %d is empty." % (index + 1)
	return {"text": verb, "hint": hint, "callback": activate.bind(index), "default": true,
			"disabled": not reason.is_empty()}


# Whether slot [param index]'s item binding has no copy left in the bag (G25 keeps it on the bar, Unavailable).
func _item_exhausted(index: int) -> bool:
	var run := _ctx.run
	return _ctx.hotbar.item_count_at(index, run) <= 0 or _ctx.hotbar.stack_uid_at(index, run) == 0


# The name of slot [param index]'s binding in the hotbar menu: the skill, the item with its count, or "empty".
func _slot_name(index: int) -> String:
	if _ctx.run == null or _ctx.hotbar.is_empty(index):
		return "empty"
	var skill := _ctx.hotbar.skill_at(index, _ctx.run)
	if skill != null:
		return CombatText.def_name(skill)
	var def := _ctx.hotbar.item_at(index, _ctx.run)
	if def == null:
		return "empty"
	return UiFormat.with_count(CombatText.def_name(def), maxi(_ctx.hotbar.item_count_at(index, _ctx.run), 0))


func _open_tab(tab: StringName, by_key: bool = false) -> void:
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.open_character(tab, by_key)


func _on_hovered(inside: bool, index: int) -> void:
	slot_hovered.emit(index, inside)


func _on_dropped(payload: SlotPayload, index: int) -> void:
	if _ctx == null or _ctx.hotbar == null or payload == null:
		return
	match payload.kind:
		SlotPayload.KIND_HOTBAR:
			_ctx.hotbar.swap(payload.index, index)
		SlotPayload.KIND_SKILL:
			var skill := payload.def as SkillDef
			if skill != null:
				_ctx.hotbar.assign(index, HotbarModel.KIND_SKILL, String(skill.id))
		SlotPayload.KIND_BAG:
			var def := payload.def as ItemDef
			if def != null:
				_ctx.hotbar.assign(index, HotbarModel.KIND_ITEM, String(def.id))
	Audio.play(&"ui_drop")


func _on_drop_refused(_payload: SlotPayload, reason: String) -> void:
	if reason.is_empty():
		return
	Overlay.toast(reason, &"warning")
	Audio.play(&"ui_error")


func _on_drag_ended(payload: SlotPayload, successful: bool) -> void:
	if _ctx == null or _ctx.hotbar == null or payload == null or not payload.is_from(SlotPayload.KIND_HOTBAR):
		return
	if payload.released_outside(successful):
		_ctx.hotbar.clear_slot(payload.index)


func _on_wait_pressed() -> void:
	if _ctx == null or _ctx.world_input == null:
		return
	_ctx.world_input.perform(&"rest" if Input.is_key_pressed(KEY_SHIFT) else &"wait")


func _on_wait_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or button.button_index != MOUSE_BUTTON_RIGHT:
		return
	_wait.accept_event()
	var at := _wait.get_global_transform_with_canvas() * button.position
	var rest_key := UiFormat.action_text(&"rest")
	var entries: Array[Dictionary] = [
		{"text": "Wait a turn", "hint": "1 TURN", "callback": _perform.bind(&"wait"), "default": true},
		{"text": "Rest until mana is full", "hint": rest_key if not rest_key.is_empty() else "SHIFT+R",
				"callback": _perform.bind(&"rest")},
	]
	if _ctx.run != null and _ctx.run.party != null and not _ctx.run.party.living().is_empty():
		var wait_key := UiFormat.action_text(&"wait_party")
		entries.append({"text": "Wait for the party", "hint": wait_key if not wait_key.is_empty() else "Z",
				"callback": _perform.bind(&"wait_party")})
	var sneak := sneak_entry()
	if not sneak.is_empty():
		entries.append(sneak)
	Overlay.context_menu(at, entries, self)


## Addition (UI_DESIGN 22.3): the Wait slot menu's sneaking row: "Sneak" or, while sneaking, "Stop sneaking" with the
## live key; disabled with the refusal as its hint in a bout; {} without stealth rules.
func sneak_entry() -> Dictionary:
	if _ctx == null or _ctx.run == null or _ctx.run.stealth == null or not _ctx.run.stealth.is_active():
		return {}
	var sneaking := _ctx.run.is_sneaking()
	var refusal := "" if sneaking else _ctx.run.stealth.sneak_reason(_ctx.run)
	var key := UiFormat.action_text(&"toggle_sneak")
	return {"text": "Stop sneaking" if sneaking else "Sneak",
			"hint": refusal if not refusal.is_empty() else (key if not key.is_empty() else "SHIFT+S"),
			"callback": _perform.bind(&"toggle_sneak"), "disabled": not refusal.is_empty()}


func _perform(action: StringName) -> void:
	if _ctx != null and _ctx.world_input != null:
		_ctx.world_input.perform(action)


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.RARITY_PIPS or String(key).begins_with(Settings.CONTROLS_SECTION):
		refresh()
