class_name PoiDialog
extends PanelContainer
## The POI dialogs (GDD §15.4 "POI dialogs", §13.3, §13.7-13.9; mockup screens 10, 12, 22, 23; DD's EncounterWindow
## shell rebuilt): one exclusive dialog for the quest giver (offer, in progress, ready with a choice of three and Shift
## compare, done), the fountain (ready, cooling, scorched, refused), the clue site (uninspected, INSPECTED) and the
## campfire (the camp summary). A 68 × 68 portrait well, the name, a micro subtitle ("QUEST GIVER · FERNHOLLOW WOOD",
## "SIGN OF MORVATH" in the hunt's colour), the body, then the buttons right-aligned with the primary last: Esc is
## Leave, Enter the primary, after a 0.25-s guard against a misinput; a 1-turn button carries a "1 TURN" chip; a
## refusal prints inline in danger. Opening it is free (a bump, E or a click); its act costs a turn: the dialog closes,
## then the act is submitted and the round replays; bumping again reopens it free.
##
## It sits on the Overlay's modal stack over a map-area scrim, so it takes every key and click like a modal (the
## InputRouter's Overlay state, above targeting and the world); the tooltip presenter lifts its layer over the modal
## while a reward well's tooltip shows, so the wells keep their tooltips and Shift compare (GDD §15.1's exclusive
## windows). An information panel (review change 3): it rises and sinks (UiMotion.panel_rise / panel_sink), never
## scales.

## Emitted once when the dialog closed (Leave, Esc, an act).
signal closed

## The quest giver's width (GDD §15.4: 360 for quests).
const QUEST_WIDTH := 360
## Every other dialog's width.
const WIDTH := 320
## The portrait well's side (a 64-px sprite inside a 2-px inset).
const WELL := 68
## The reward wells' side.
const REWARD_SLOT := 36
## The misinput guard after opening, in seconds (GDD §15.8: "a 0.25-s dialog guard").
const GUARD_SECONDS := 0.25

var _ctx: WorldContext = null
var _prop_id: int = 0
var _window: StringName = &""
var _opened_at: float = 0.0
var _choice: int = -1
var _closing: bool = false
var _column: VBoxContainer
var _portrait: TextureRect
var _name: Label
var _subtitle: Label
var _body: VBoxContainer
var _refusal: Label
var _buttons: HBoxContainer
var _primary: PixelButton = null
var _act: int = -1
var _wells: Array[SlotView] = []
var _items: Array = []
var _pick_label: Label = null


## Opens the dialog of POI prop [param prop_id] ([param window]: &"quest", &"fountain", &"clue" or &"camp", as
## PoiWorld.interact names it) on the Overlay's modal stack, centred in the free rect over a map-area scrim.
static func open_for(ctx: WorldContext, prop_id: int, window: StringName) -> PoiDialog:
	var dialog := PoiDialog.new()
	dialog.bind(ctx, prop_id, window)
	var area := ctx.map_area_rect() if ctx != null else Rect2()
	Overlay.push_modal(dialog, &"ModalScrim", false, area)
	dialog.place_in(ctx.free_rect() if ctx != null else Rect2())
	UiMotion.panel_rise(dialog)
	return dialog


func _init() -> void:
	theme_type_variation = &"DialogPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _ready() -> void:
	UiMotion.lock_scale(self)
	TooltipPresenter.lift_over_modal(self, true)


func _exit_tree() -> void:
	TooltipPresenter.lift_over_modal(self, false)


func _input(event: InputEvent) -> void:
	# The InputRouter routes the top modal's keys here (Overlay.handle_input); without one the dialog reads them itself.
	if _closing or Overlay.top_modal() != self or not is_visible_in_tree() or not (event is InputEventKey):
		return
	var viewport := get_viewport()
	if handle_input(event):
		viewport.set_input_as_handled()


## Binds the dialog and builds its contents.
func bind(ctx: WorldContext, prop_id: int, window: StringName) -> void:
	_ctx = ctx
	_prop_id = prop_id
	_window = window
	_opened_at = UiMotion.now()
	custom_minimum_size = Vector2(QUEST_WIDTH if window == &"quest" else WIDTH, 0)
	# An autowrapped label measured narrower than it shows reports a tall minimum height (the dialog would grow).
	_refusal.custom_minimum_size = Vector2(custom_minimum_size.x - 30.0, 0)
	rebuild()


## Centres the dialog in [param rect] (the free rect; the canvas without one).
func place_in(rect: Rect2) -> void:
	if not rect.has_area():
		rect = get_viewport_rect() if is_inside_tree() else Rect2(0, 0, 960, 540)
	reset_size()
	var panel_size := get_combined_minimum_size()
	size = panel_size
	position = (rect.position + (rect.size - panel_size) / 2.0).round()


## The POI prop shown.
func poi_id() -> int:
	return _prop_id


## The dialog kind (&"quest", &"fountain", &"clue", &"camp").
func window_kind() -> StringName:
	return _window


## The chosen reward of a choice of three (-1: none yet).
func choice() -> int:
	return _choice


## The primary button (null for the campfire and a done quest).
func primary_button() -> PixelButton:
	return _primary


## The reward wells (a ready quest's).
func reward_wells() -> Array[SlotView]:
	return _wells.duplicate()


## The inline refusal shown ("" for none).
func refusal_text() -> String:
	return _refusal.text if _refusal.visible else ""


## Every line shown, top to bottom, as plain text (tests, captures).
func shown_lines() -> PackedStringArray:
	var out := PackedStringArray([_name.text, _subtitle.text])
	for node: Node in _body.find_children("*", "", true, false):
		if node is Label and (node as Label).is_visible_in_tree():
			out.append((node as Label).text)
	if _refusal.visible:
		out.append(_refusal.text)
	for node: Node in _buttons.get_children():
		if node is Button:
			out.append("[%s]" % (node as Button).text)
	return out


## Picks reward [param index] of a choice of three (the pick is framed in the accent; Complete enables).
func pick(index: int) -> void:
	if index < 0 or index >= _wells.size():
		return
	_choice = index
	for i in _wells.size():
		_wells[i].selected = i == index
	if _pick_label != null and index < _items.size():
		var def: ItemDef = _items[index]
		_pick_label.text = "%s · %s" % [ItemText.item_name(def), ItemTooltips.subtitle(def)]
	_refresh_primary()


## Shows reward well [param index]'s tooltip (after the delay, or at once for the keyboard), straight through the
## presenter: Overlay.show_tooltip refuses every owner while a modal is open, and this dialog is one (GDD §15.1's
## exclusive windows keep their tooltips; the presenter lifts its layer over the modal while the dialog is open).
func show_well_tooltip(index: int, immediate: bool = false) -> void:
	if index < 0 or index >= _wells.size():
		return
	var tip := _reward_tooltip(index)
	if tip != null:
		Overlay.tooltips().request(_wells[index], tip, immediate)


## The modal's keys (the Overlay hands them while it is the top modal): Esc leaves, Enter acts, Left/Right pick a
## reward. Every key is consumed (nothing below a modal sees it).
func handle_input(event: InputEvent) -> bool:
	if _closing or not (event is InputEventKey) or not event.is_pressed():
		return event is InputEventKey
	if InputRouter.matches(event, &"cancel"):
		leave()
		return true
	var action := DungeonWindow.action_of(event)
	match action:
		&"confirm":
			act()
		&"move_w":
			if not _wells.is_empty():
				pick(posmod(_choice - 1, _wells.size()) if _choice >= 0 else 0)
				show_well_tooltip(_choice, true)
		&"move_e":
			if not _wells.is_empty():
				pick(posmod(_choice + 1, _wells.size()) if _choice >= 0 else 0)
				show_well_tooltip(_choice, true)
	return true


## Leave (Esc): closes the dialog, no turn.
func leave() -> void:
	close_dialog()


## The primary act (Enter or a click): refused inline while it cannot go (or within the guard); else the dialog closes
## and the 1-turn act is submitted.
func act() -> void:
	if _primary == null or _act < 0 or _closing:
		return
	if UiMotion.now() - _opened_at < GUARD_SECONDS:
		return
	var reason := _act_reason()
	if not reason.is_empty():
		_show_refusal(reason)
		if _primary != null:
			_primary.shake()
		return
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null:
		return
	var action := PoiAction.new(session.hunt, _prop_id, _act, _choice)
	var input := _ctx.input
	close_dialog()
	if input != null:
		# Gate D (GDD §16.13, D2's request): a quest giver's Accept sounds quest_accept.
		if _act == PoiAction.Act.ACCEPT:
			HuntMoments.play_cue(&"quest_accept")
		input.request_action(action)


## Closes the dialog (it sinks out; input is never blocked by its picture).
func close_dialog() -> void:
	if _closing:
		return
	_closing = true
	for well: SlotView in _wells:
		Overlay.hide_tooltip(well)
	# S19's sink: the picture of the dialog sinks and fades where it stood; the dialog itself leaves the modal stack at
	# once (input is never blocked by the picture) and is freed when the sink ends.
	var picture := UiMotion.ghost_of(self)
	var host := get_parent()
	Overlay.pop_modal(self)
	visible = false
	if host != null and is_instance_valid(host) and UiMotion.motion_level() != Settings.MOTION_OFF:
		host.add_child(self)
		UiMotion.vanish(self, Vector2(0.0, UiMotion.POPUP_SINK), UiMotion.POPUP_SECONDS, true, false, picture)
	else:
		if picture != null:
			picture.free()
		queue_free()
	closed.emit()


## Rebuilds the body from the session (the dialog stays open while nothing changes: the world waits under a modal).
func rebuild() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	_wells.clear()
	_items.clear()
	_pick_label = null
	_primary = null
	_act = -1
	_refusal.visible = false
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	var prop := session.registry.get_entity(_prop_id) if session != null and session.registry != null else null
	if session == null or session.hunt == null or prop == null:
		_name.text = "Nothing here"
		_subtitle.text = ""
		_add_leave()
		return
	_portrait.texture = prop.template.texture if prop.template != null else null
	match _window:
		&"quest":
			_build_quest(session, prop)
		&"fountain":
			_build_fountain(session, prop)
		&"clue":
			_build_clue(session, prop)
		&"camp":
			_build_camp(session, prop)
		_:
			_name.text = prop.display_name()
			_add_leave()


# --- The dialogs -----------------------------------------------------------------------------------------------------


func _build_quest(session: WorldSession, prop: Entity) -> void:
	var book := session.hunt.quests
	var view := book.view(session, _prop_id)
	var quest: QuestState = view.get("quest")
	_name.text = str(view.get("giver", prop.display_name()))
	if view.get("portrait") != null:
		_portrait.texture = view["portrait"]
	var region := quest.giver_region if quest != null else ""
	_subtitle.text = ("QUEST GIVER" + (UiFormat.SEPARATOR + region if not region.is_empty() else "")).to_upper()
	_subtitle.theme_type_variation = &"MicroDimLabel"
	_subtitle.self_modulate = Color.WHITE
	if quest == null:
		_add_leave()
		return
	var state: StringName = view.get("view", &"")
	var title_row := _row()
	var glyph := _label("?" if state == &"ready" else ("!" if state == &"offer" else ""),
			&"QuestGlyph" if not quest.is_clue() else &"HuntHeadingLabel")
	if quest.is_clue():
		glyph.self_modulate = HuntInfo.color(session)
	if not glyph.text.is_empty():
		title_row.add_child(glyph)
	var title_label := _label(str(view.get("title", "")), &"HeadingLabel")
	title_row.add_child(title_label)
	_body.add_child(title_row)
	var story := str(view.get("story", ""))
	if not story.is_empty():
		_body.add_child(_wrapped("\"%s\"" % story if not story.begins_with("\"") else story, &"BodyLabel"))
	match state:
		&"offer", &"progress":
			_section("THE TASK")
			_body.add_child(_task_row(quest, book))
			if state == &"progress":
				var hint := str(view.get("hint", ""))
				if not hint.is_empty():
					_body.add_child(_wrapped(hint, &"MutedLabel"))
			_section("REWARDS")
			_body.add_child(_label(QuestTooltips.reward_text(quest, session), &"XpLabel"))
			if quest.is_clue():
				var intel := _label("+1 Lair Intel", &"HuntLabel")
				intel.self_modulate = HuntInfo.color(session)
				_body.add_child(intel)
			_add_leave()
			if state == &"offer":
				_add_primary("Accept", PoiAction.Act.ACCEPT)
			else:
				_add_primary("Complete", PoiAction.Act.COMPLETE)
				var reason := str(view.get("reason", ""))
				if quest.goal() == Enums.QuestGoal.COLLECT and not reason.is_empty():
					_show_refusal(reason)
		&"ready":
			_section("THE TASK")
			_body.add_child(_task_row(quest, book))
			_section("REWARDS")
			_body.add_child(_label("%d XP · %d gold" % [int(view.get("xp", 0)), int(view.get("gold", 0))], &"XpLabel"))
			if quest.is_clue():
				var intel := _label("+1 Lair Intel", &"HuntLabel")
				intel.self_modulate = HuntInfo.color(session)
				_body.add_child(intel)
			_items = view.get("items", [])
			var choose := quest.def.reward_item == Enums.QuestReward.CHOICE_OF_THREE and _items.size() > 1
			if choose:
				var caption := _label("CHOOSE 1 OF %d · SHIFT COMPARES" % _items.size(), &"MicroDimLabel")
				_body.add_child(caption)
			var wells := _row()
			for i in _items.size():
				var def: ItemDef = _items[i]
				var well := SlotView.new(&"ItemSlot")
				well.custom_minimum_size = Vector2(REWARD_SLOT, REWARD_SLOT)
				well.size = Vector2(REWARD_SLOT, REWARD_SLOT)
				well.item_icon = def.icon
				well.item_def = def
				well.count = 1
				well.rarity_color = ItemText.rarity_color(def, session.game)
				well.hovered.connect(func(inside: bool) -> void:
					if inside:
						show_well_tooltip(i)
					else:
						Overlay.hide_tooltip(_wells[i]))
				well.clicked.connect(func(_shift: bool) -> void: pick(i))
				well.double_clicked.connect(func() -> void:
					pick(i)
					act())
				wells.add_child(well)
				_wells.append(well)
			_body.add_child(wells)
			_pick_label = _label("", &"MutedLabel")
			_pick_label.clip_text = true
			_pick_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_body.add_child(_pick_label)
			_add_leave()
			_add_primary("Complete", PoiAction.Act.COMPLETE)
			var ready_reason := str(view.get("reason", ""))
			if not ready_reason.is_empty() and ready_reason != "Choose your reward first.":
				_show_refusal(ready_reason)
			if not choose and not _items.is_empty():
				pick(0)
			elif choose:
				# BE phase E2: the keys pick too (Left / Right, handle_input), so the hint names them.
				_pick_label.text = "Click a reward, or press Left / Right, to choose it."
		_:
			var closing := str(view.get("closing", ""))
			if not closing.is_empty():
				_body.add_child(_wrapped(closing, &"MutedLabel"))
			_add_leave()
	_refresh_primary()


func _build_fountain(session: WorldSession, prop: Entity) -> void:
	var view := session.hunt.pois.view(session, _prop_id)
	var state := int(view.get("state", -1))
	_name.text = str(view.get("title", prop.display_name()))
	var word := "READY"
	match state:
		Enums.FountainState.COOLING:
			word = "COOLING %d" % int(view.get("turns_left", 0))
		Enums.FountainState.SCORCHED:
			word = "SCORCHED"
	_subtitle.text = "FOUNTAIN · " + word
	_subtitle.theme_type_variation = &"MicroDimLabel"
	var text := str(view.get("text", ""))
	if not text.is_empty():
		_body.add_child(_wrapped(text, &"BodyLabel"))
	match state:
		Enums.FountainState.COOLING:
			_body.add_child(_wrapped("Flows again in %s." % UiFormat.count_noun(int(view.get("turns_left", 0)), "turn"),
					&"WarningLabel"))
		Enums.FountainState.SCORCHED:
			var fountain := session.hunt.pois.state_of(_prop_id) as FountainState
			var by := fountain.scorched_by if fountain != null and not fountain.scorched_by.is_empty() else "a boss"
			_body.add_child(_wrapped("Scorched by %s: dry for good. No Scroll of Recall can reach it." % by,
					&"DangerLabel"))
		_:
			_body.add_child(_wrapped(fountain_preview(session, prop), &"SuccessLabel"))
	_add_leave()
	if state != Enums.FountainState.SCORCHED:
		_add_primary(str(view.get("act_label", "Drink")) if not str(view.get("act_label", "")).is_empty() \
				else "Drink", PoiAction.Act.DRINK)
	var reason := str(view.get("reason", ""))
	if state == Enums.FountainState.READY and not reason.is_empty():
		_show_refusal(reason)
	_refresh_primary()


func _build_clue(session: WorldSession, prop: Entity) -> void:
	var view := session.hunt.pois.view(session, _prop_id)
	var clue := session.hunt.pois.state_of(_prop_id) as ClueSiteState
	_name.text = str(view.get("title", prop.display_name()))
	_subtitle.text = ("SIGN OF %s" % HuntInfo.boss_name(session)).to_upper()
	_subtitle.theme_type_variation = &"HuntMicroLabel"
	_subtitle.self_modulate = HuntInfo.color(session)
	var text := str(view.get("text", ""))
	if not text.is_empty():
		_body.add_child(_wrapped(text, &"BodyLabel"))
	if bool(view.get("inspected", false)):
		var chip := UiChip.new("INSPECTED", &"ChipDim")
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_body.add_child(chip)
		var story := str(view.get("story", ""))
		if not story.is_empty():
			_body.add_child(_wrapped(story, &"MutedLabel"))
		_add_leave()
	else:
		var level := HuntInfo.intel_level(session)
		var xp := session.experience.gain_for(clue.xp) if clue != null and session.experience != null else 0
		var gain := "+1 Lair Intel (%d » %d)" % [level, mini(level + 1, LairIntel.MAX_LEVEL)]
		if level >= LairIntel.MAX_LEVEL:
			gain = "Lair Intel is full"
		var line := _label(gain + (" · +%d XP" % xp if xp > 0 else ""), &"HuntLabel")
		line.self_modulate = HuntInfo.color(session)
		_body.add_child(line)
		_add_leave()
		_add_primary(str(view.get("act_label", "")) if not str(view.get("act_label", "")).is_empty() else "Inspect",
				PoiAction.Act.INSPECT)
	_refresh_primary()


func _build_camp(session: WorldSession, _prop: Entity) -> void:
	var view := session.hunt.pois.view(session, _prop_id)
	_name.text = str(view.get("title", Pois.CAMP_NAME))
	_subtitle.text = "CAMPFIRE · HUNTER'S CAMP"
	_subtitle.theme_type_variation = &"MicroDimLabel"
	var summary: Dictionary = view.get("summary", {})
	_section("THE HUNT")
	var stages := session.clock.stages if session.clock != null else CorruptionClock.STAGES
	var clock_line := "Stage %d/%d · %s left" % [session.stage(), stages,
			UiFormat.count_noun(session.turns_left(), "turn")]
	_body.add_child(_label(clock_line, &"BodyLabel"))
	var intel := _label("Lair Intel %d/%d" % [int(summary.get("intel", 0)), LairIntel.MAX_LEVEL], &"HuntLabel")
	intel.self_modulate = HuntInfo.color(session)
	_body.add_child(intel)
	var intel_line := str(summary.get("intel_line", ""))
	if not intel_line.is_empty():
		_body.add_child(_wrapped(intel_line, &"MutedLabel"))
	_section("FOUNTAINS")
	var rows: Array = summary.get("fountains", [])
	if rows.is_empty():
		_body.add_child(_label("None found yet.", &"DimLabel"))
	for row: Dictionary in rows:
		var state := int(row.get("state", 0))
		var word := "ready"
		var variation := &"SuccessLabel"
		match state:
			Enums.FountainState.COOLING:
				word = "cooling %d" % int(row.get("turns_left", 0))
				variation = &"WarningLabel"
			Enums.FountainState.SCORCHED:
				word = "scorched"
				variation = &"DangerLabel"
		var line := _row()
		line.add_child(_label(str(row.get("name", "")), &"BodyLabel"))
		line.add_child(_label(word, variation))
		_body.add_child(line)
	_section("REST")
	var rest_key := DungeonWindow.key_text(&"rest", "SHIFT+R")
	_body.add_child(_wrapped("Rest within 2 cells (%s): +2%% Max HP per round." % rest_key, &"BodyLabel"))
	_add_leave()


## The fountain's preview line (GDD §15.4): "HP 41 » 108 · Energy 3 » 18 · cleanses Burn, Chilled", ending
## "· recharges Second Wind" while the hero's Second Wind is spent.
static func fountain_preview(run: RunSession, _prop: Entity) -> String:
	var hero := run.player if run != null else null
	if hero == null or hero.stats == null:
		return ""
	var parts := PackedStringArray()
	var hp := hero.stats.hp
	parts.append("HP %d » %d" % [roundi(hp.current), roundi(hp.maximum())])
	var pool := hero.stats.mana
	if pool.maximum() > 0.0:
		parts.append("%s %d » %d" % [HuntInfo.pool_word(run), roundi(pool.current), roundi(pool.maximum())])
	var cleansed := PackedStringArray()
	if hero.conditions != null:
		for inst: ConditionInstance in hero.conditions.instances():
			if inst.def != null and inst.def.is_harmful and not cleansed.has(inst.def.display_name):
				cleansed.append(inst.def.display_name)
	if not cleansed.is_empty():
		parts.append("cleanses " + ", ".join(cleansed))
	if _second_wind_spent(hero):
		parts.append("recharges Second Wind")
	return UiFormat.join(parts)


static func _second_wind_spent(hero: Entity) -> bool:
	return hero != null and DeathWardPassive.spent_count(hero) > 0


# --- Building ------------------------------------------------------------------------------------------------------


func _build() -> void:
	_column = VBoxContainer.new()
	_column.theme_type_variation = &"GapColumn"
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(head)
	var well := PanelContainer.new()
	well.theme_type_variation = &"InsetPanel"
	well.custom_minimum_size = Vector2(WELL, WELL)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(well)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(64, 64)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_portrait)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	_name = _label("", &"HeadingLabel")
	names.add_child(_name)
	_subtitle = _label("", &"MicroDimLabel")
	names.add_child(_subtitle)
	_body = VBoxContainer.new()
	_body.theme_type_variation = &"GapColumn"
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_body)
	_refusal = _label("", &"DangerLabel")
	_refusal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refusal.visible = false
	_column.add_child(_refusal)
	_buttons = HBoxContainer.new()
	_buttons.theme_type_variation = &"ButtonRow"
	_buttons.alignment = BoxContainer.ALIGNMENT_END
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(_buttons)


func _add_leave() -> void:
	var leave_button := PixelButton.new("Leave", &"ActionButton", DungeonWindow.key_text(&"cancel", "ESC"))
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.hover_scale = UiSpring.BUTTON_HOVER
	leave_button.confirmed.connect(leave)
	_buttons.add_child(leave_button)


# BE phase E2: an unused row made here never entered the tree, so every dialog with a primary button leaked a node
# (and its theme's textures) until exit; the button and its turn chip sit in the button row itself.
func _add_primary(text: String, act_kind: int) -> void:
	_primary = PixelButton.new(text, &"PrimaryButton")
	_primary.focus_mode = Control.FOCUS_NONE
	_primary.hover_scale = UiSpring.BUTTON_HOVER
	_primary.confirmed.connect(act)
	_act = act_kind
	_buttons.add_child(_primary)
	var chip := UiChip.new("1 TURN", &"TurnChip")
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons.add_child(chip)


func _refresh_primary() -> void:
	if _primary == null:
		return
	_primary.disabled = not _act_reason().is_empty()


func _act_reason() -> String:
	var session := HuntInfo.session_of(_ctx.run if _ctx != null else null)
	if session == null or session.hunt == null or _act < 0:
		return Pois.NOWHERE_REASON
	if _act == PoiAction.Act.COMPLETE and _items.size() > 1 and _choice < 0:
		var quest := session.hunt.quests.of_giver(_prop_id)
		if quest != null and quest.def.reward_item == Enums.QuestReward.CHOICE_OF_THREE:
			return "Choose your reward first."
	return session.hunt.act_reason(session, _prop_id, _act, _choice)


func _show_refusal(reason: String) -> void:
	_refusal.text = reason
	_refusal.visible = not reason.is_empty()
	reset_size()


func _reward_tooltip(index: int) -> TooltipContent:
	if index < 0 or index >= _items.size():
		return null
	var run := _ctx.run if _ctx != null else null
	var tip := ItemTooltips.build(_items[index], run, 1, ItemTooltips.CONTEXT_REWARD)
	tip.placement = TooltipContent.Placement.MENU
	return tip


func _task_row(quest: QuestState, book: QuestBook) -> HBoxContainer:
	var row := _row()
	var is_ready := quest.state == Enums.QuestState.READY
	var task := _label(book.task_line(quest), &"SuccessLabel" if is_ready else &"BodyLabel")
	row.add_child(task)
	if quest.state != Enums.QuestState.AVAILABLE:
		var bar := ProgressBar.new()
		bar.theme_type_variation = &"XpBar"
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.0
		bar.value = QuestTooltips.progress_fraction(quest)
		bar.custom_minimum_size = Vector2(60, 4)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
	return row


func _section(text: String) -> void:
	var label := _label(text, &"SectionHeader")
	label.uppercase = true
	_body.add_child(label)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _wrapped(text: String, variation: StringName) -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(float(custom_minimum_size.x) - 30.0, 0)
	return label
