extends RefCounted
## The dungeon states of the screenshot tool (tools/screenshot.tscn, M17). Each state starts the fixture's daily in the
## real scenes/dungeon/dungeon.tscn (ShotSession.dungeon), stages what it needs (enemies through EntityFactory, a pile
## through ItemPiles.drop) and builds its picture with real key and mouse events or the play and window modules'
## public APIs (UI_DESIGN 3-8), then returns "" or what went wrong. World hovers go through ShotDungeon.hover with a
## zero tooltip delay (a windowed capture cannot rest the OS pointer on a cell). Replays run at the Instant speed,
## except in the motion states, which play at the normal speed and are timed from the replay's own events.

const ShotUtil := preload("res://tools/screenshot/shot_util.gd")
const ShotSession := preload("res://tools/screenshot/shot_session.gd")
const ShotDungeon := preload("res://tools/screenshot/shot_dungeon.gd")
const ShotFixture := preload("res://tools/screenshot/shot_fixture.gd")
## The goblin template every staged fight uses.
const GOBLIN := &"enemy.goblin"


## The states of this file, in capture order: [code]{id, about, method}[/code].
func registry() -> Array[Dictionary]:
	return [
		{"id": "run_banner", "about": "Dungeon start: the floor banner over the map (0.5 s in)", "method": "s_run_banner"},
		{"id": "run_idle", "about": "Dungeon idle at spawn: HUD, sidebar, the exit door and the stash beside the hero",
				"method": "s_run_idle"},
		{"id": "run_hover_enemy", "about": "A Goblin hovered: its world tooltip, HP bar, outline and threat zone",
				"method": "s_run_hover_enemy"},
		{"id": "run_hover_pile", "about": "An item pile (dagger and gold) hovered: its tooltip and the path to it",
				"method": "s_run_hover_pile"},
		{"id": "run_look", "about": "Look mode (x, then Tab) on a Goblin: cursor, anchored tooltip, sidebar caption",
				"method": "s_run_look"},
		{"id": "run_target_blast", "about": "Fireball (1) aimed at three Goblins: blast area, predicted-damage labels, "
				+ "cast panel, target card", "method": "s_run_target_blast"},
		{"id": "run_target_bolt", "about": "Frost Bolt (2) aimed at a Goblin: range, line of fire, brackets, card",
				"method": "s_run_target_bolt"},
		{"id": "run_hotbar_hover", "about": "The pointer over the Fireball hotbar slot: tooltip, caption, range preview",
				"method": "s_run_hotbar_hover"},
		{"id": "run_danger_map", "about": "The danger map (f) with two Goblins near the hero", "method": "s_run_danger_map"},
		{"id": "run_sneak", "about": "Sneaking (Shift+S): the SNEAK chip, the faded hero, a suspicious Goblin (z?)",
				"method": "s_run_sneak"},
		{"id": "run_travel_path", "about": "A far cell hovered: the travel path preview and the TRAVEL hint chip",
				"method": "s_run_travel_path"},
		{"id": "run_cell_menu", "about": "The cell context menu of a Goblin's cell (right click)",
				"method": "s_run_cell_menu"},
		{"id": "run_bag", "about": "The Character window, Bag tab (i)", "method": "s_run_bag"},
		{"id": "run_item_tooltip", "about": "Bag: the pointer over the Long Sword, its tooltip with IF EQUIPPED",
				"method": "s_run_item_tooltip"},
		{"id": "run_item_compare", "about": "Bag: the Long Sword's tooltip with Shift held (the comparison panel)",
				"method": "s_run_item_compare"},
		{"id": "run_stats", "about": "The Character window, Stats tab (c) with 2 unspent points", "method": "s_run_stats"},
		{"id": "run_skills", "about": "The Character window, Skills tab (s)", "method": "s_run_skills"},
		{"id": "run_stash", "about": "The Stash tab after bumping the stash chest", "method": "s_run_stash"},
		{"id": "run_inspect", "about": "The Inspect window (v) on a Goblin", "method": "s_run_inspect"},
		{"id": "run_windows_docked", "about": "Bag (right dock) and Inspect (left dock) open together",
				"method": "s_run_windows_docked"},
		{"id": "run_messages", "about": "The Messages window (p) after a few refused commands", "method": "s_run_messages"},
		{"id": "run_map", "about": "The map overlay (m)", "method": "s_run_map"},
		{"id": "run_quaff_prompt", "about": "The quaff verb prompt (q)", "method": "s_run_quaff_prompt"},
		{"id": "run_escape_menu", "about": "The escape menu (Esc)", "method": "s_run_escape_menu"},
		{"id": "run_settings", "about": "Settings opened from the escape menu (S) over the run",
				"method": "s_run_settings"},
		{"id": "run_help", "about": "The help overlay in a run (F1)", "method": "s_run_help"},
		{"id": "run_leave_dialog", "about": "The leave dialog (the leave key, the hero on the exit door)",
				"method": "s_run_leave_dialog"},
		{"id": "run_drop_confirm", "about": "Dropping the rare Wand of Fireball: the confirmation dialog",
				"method": "s_run_drop_confirm"},
		{"id": "run_toast", "about": "A refused rest (Shift+R at full health and mana): the warning toast",
				"method": "s_run_toast"},
		{"id": "run_tip", "about": "Tips on: the first-run tip toast after the opening", "method": "s_run_tip"},
		{"id": "run_target_out_of_range", "about": "Frost Bolt aimed seven cells east of the hero: the refusal line",
				"method": "s_run_target_out_of_range"},
		{"id": "run_inview_tooltip", "about": "The pointer over a Goblin's In-view row: its tooltip with the row footer",
				"method": "s_run_inview_tooltip"},
		{"id": "run_stats_tooltip", "about": "Stats tab: Down onto the Dexterity row, its breakdown tooltip",
				"method": "s_run_stats_tooltip"},
		{"id": "stats_tab_five", "about": "Stats tab (milestone 17): every row filled, a planned point, Guarded",
				"method": "s_stats_tab_five"},
		{"id": "run_skill_tooltip", "about": "Skills tab: the pointer over the Frost Bolt row, its tooltip",
				"method": "s_run_skill_tooltip"},
		{"id": "run_bag_menu", "about": "Bag: a right click on the Stale Bread, the item context menu",
				"method": "s_run_bag_menu"},
		{"id": "run_split_picker", "about": "Bag: splitting the Stale Bread, the quantity picker",
				"method": "s_run_split_picker"},
		{"id": "run_conditions", "about": "Guard cast (4) and Poisoned applied: condition chips, the pointer on one",
				"method": "s_run_conditions"},
		{"id": "run_abandon_dialog", "about": "The escape menu's Abandon (A): the abandon dialog of a normal character",
				"method": "s_run_abandon_dialog"},
		{"id": "run_quit_dialog", "about": "The window's close request during a run: the quit dialog",
				"method": "s_run_quit_dialog"},
		{"id": "run_descend_prompt", "about": "The hero on the stairs, > with Confirm descending set to Always: the prompt",
				"method": "s_run_descend_prompt"},
		{"id": "run_floor2", "about": "After going down: floor 2's banner (0.5 s in)", "method": "s_run_floor2"},
		{"id": "run_combat_texts", "about": "Fireball's blast on three Goblins mid-replay: floating damage numbers",
				"method": "s_run_combat_texts"},
		{"id": "run_level_up", "about": "A kill that levels the hero up: the level-up beat (text, XP bar, toast)",
				"method": "s_run_level_up"},
		{"id": "run_death", "about": "The hero killed by a Goblin: the death darkening (curtain at about half)",
				"method": "s_run_death"},
		{"id": "hud_encounter", "about": "A wandering merchant beside the hero: the encounter window (25.2)",
				"method": "s_hud_encounter"},
		{"id": "hud_champion_door", "about": "The hero in front of a runed door: the door's window (26.2)",
				"method": "s_hud_champion_door"},
		{"id": "hud_champion", "about": "The door opened: the Ogre Champion over its halo, its row and lines (26.4)",
				"method": "s_hud_champion"},
		{"id": "run_biome_lair", "about": "The daily's floor drawn as the Lair: its tiles, tint and stairs (CU30)",
				"method": "s_run_biome_lair"},
		{"id": "run_biome_abyss", "about": "The same floor as the Abyss: its colour-shifting walls (CU68)",
				"method": "s_run_biome_abyss"},
		{"id": "run_dressing", "about": "Beside a decoration, a Goblin killed: its blood and its gold pile (CU31, CU32)",
				"method": "s_run_dressing"},
		{"id": "rooms_bare", "about": "The Ice Caves' fullest room: the Bare tier, 2 % of the cells (FR2)",
				"method": "s_rooms_bare"},
		{"id": "rooms_sparse", "about": "The Snake Pit's fullest room: the Sparse tier, 6 % (FR2)",
				"method": "s_rooms_sparse"},
		{"id": "rooms_furnished", "about": "The Marble Halls' fullest room: the Furnished tier, 10 %, colonnades "
				+ "(FR2, FR3)",
				"method": "s_rooms_furnished"},
		{"id": "rooms_dense", "about": "The Lair's fullest room: the Dense tier, 15 %, clumps (FR2, FR3)",
				"method": "s_rooms_dense"},
		{"id": "rooms_overgrown", "about": "The Verdant Grove's fullest room: the Overgrown tier, 22 %, clumps "
				+ "(FR2, FR3)",
				"method": "s_rooms_overgrown"},
		{"id": "traps_found", "about": "A sneaking hero two cells from a trap it just spotted, drawn on the floor (FR9, "
				+ "UI_DESIGN 30.1)",
				"method": "s_traps_found"},
		{"id": "traps_fog", "about": "The found trap remembered in the fog, dimmed, its warning dot on the minimap "
				+ "(UI_DESIGN 30.1, 30.2)",
				"method": "s_traps_fog"},
		{"id": "traps_hover", "about": "The hover over a found trap: its name, its effect, who sets it off (UI_DESIGN "
				+ "30.2)",
				"method": "s_traps_hover"},
		{"id": "traps_kinds", "about": "The five kinds found in a row: blade, net, dart, teleport, alarm (FR11)",
				"method": "s_traps_kinds"},
	]


## The floor banner half a second after the start.
func s_run_banner(s: ShotSession) -> String:
	var d := await s.dungeon()
	if d == null:
		return s.failure
	await ShotUtil.seconds(s.tree, 0.5)
	if not d.ctx.hud.floor_banner().is_showing():
		return "the floor banner is not showing"
	return ""


## The dungeon at spawn once the banner faded.
func s_run_idle(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	return s.failure if d == null else ""


## A Goblin three or four cells away, hovered.
func s_run_hover_enemy(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(3, 4)
	if cells.is_empty():
		return "no free cell 3-4 cells from the hero"
	var goblin := await d.spawn(GOBLIN, cells[cells.size() - 1])
	# One round, so the Goblin notices the hero (an unaware enemy threatens nothing, 6.11).
	await ShotUtil.press_action(s.tree, &"wait")
	await d.wait_idle()
	if goblin == null or not goblin.is_alive():
		return "the Goblin is gone"
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	await d.hover(goblin.cell)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 1.0):
		return "no tooltip over the hovered Goblin"
	if d.ctx.hints.zone_entity_id() != goblin.id:
		s.note("the hovered Goblin's threat zone is not drawn (CursorHints.zone_entity_id = %d)"
				% d.ctx.hints.zone_entity_id())
	await ShotUtil.frames(s.tree, 3)
	return ""


## Sneaking (Shift+S) with a Goblin four or five cells away, one round later (UI_DESIGN 22.2, 22.4): the SNEAK chip,
## the hero drawn faded, and the Goblin suspicious ("z?") when it glimpsed the hero.
func s_run_sneak(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(4, 5)
	if cells.is_empty():
		return "no free cell 4-5 cells from the hero"
	var goblin := await d.spawn(GOBLIN, cells[cells.size() - 1])
	await ShotUtil.press_action(s.tree, &"toggle_sneak")
	if not d.run.is_sneaking():
		return "Shift+S did not start sneaking"
	await ShotUtil.press_action(s.tree, &"wait")
	await d.wait_idle()
	if goblin == null or not goblin.is_alive():
		return "the Goblin is gone"
	if not goblin.brain.is_suspicious():
		s.note("the Goblin is not suspicious (noticed: %s)" % goblin.brain.noticed)
	await ShotUtil.frames(s.tree, 3)
	return ""


## A pile dropped two or three cells away, hovered.
func s_run_hover_pile(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 3)
	if cells.is_empty():
		return "no free cell 2-3 cells from the hero"
	var stacks: Array[ItemStack] = [ItemStack.new(DB.item(&"it.dagger"), 1), ItemStack.new(DB.item(&"item.gold"), 37)]
	var pile := ItemPiles.drop(d.run, cells[cells.size() - 1], stacks)
	if pile == null:
		return "the pile was not dropped"
	d.run.update_fov()
	await d.flush()
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	await d.hover(pile.cell)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 1.0):
		return "no tooltip over the hovered pile"
	await ShotUtil.frames(s.tree, 3)
	return ""


## Look mode (the look key), then Tab onto the Goblin.
func s_run_look(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 4)
	if cells.is_empty():
		return "no free cell near the hero"
	var goblin := await d.spawn(GOBLIN, cells[0])
	await ShotUtil.press_action(s.tree, &"look")
	if not d.ctx.look.is_active():
		return "the look key did not start look mode"
	for _i in 4:
		if d.ctx.look.looked_entity_id() == goblin.id:
			break
		await ShotUtil.press_action(s.tree, &"cycle_target")
	if d.ctx.look.looked_entity_id() != goblin.id:
		return "Tab never reached the Goblin in look mode"
	await ShotUtil.frames(s.tree, 8)
	return ""


## Three Goblins in a row (the middle one weak, so one label reads KILL), then 1: Fireball's targeting.
func s_run_target_blast(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var first := await _goblin_row(s, d, 3)
	if first == DungeonView.NO_CELL:
		return "no row of three free cells 3-5 cells from the hero"
	await ShotUtil.press_action(s.tree, &"hotbar_1")
	if not d.ctx.targeting.is_active():
		return "1 did not open Fireball's targeting"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## A Goblin three or four cells away, then 2: Frost Bolt's targeting.
func s_run_target_bolt(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(3, 4)
	if cells.is_empty():
		return "no free cell 3-4 cells from the hero"
	await d.spawn(GOBLIN, cells[0])
	await ShotUtil.press_action(s.tree, &"hotbar_2")
	if not d.ctx.targeting.is_active():
		return "2 did not open Frost Bolt's targeting"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## A Goblin in view and the pointer resting on the Fireball slot (7.11's hover preview).
func s_run_hotbar_hover(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(3, 4)
	if not cells.is_empty():
		await d.spawn(GOBLIN, cells[0])
	var slot := d.ctx.hud.hotbar().slot_control(0)
	if slot == null:
		return "no hotbar slot 1"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(slot))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the Fireball slot"
	await ShotUtil.frames(s.tree, 3)
	return ""


## Two Goblins two cells away, then f.
func s_run_danger_map(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 2)
	if cells.size() < 2:
		return "fewer than two free cells two cells from the hero"
	await d.spawn(GOBLIN, cells[0])
	await d.spawn(GOBLIN, cells[cells.size() - 1])
	# One round, so the Goblins notice the hero (an unaware enemy threatens nothing, 6.11).
	await ShotUtil.press_action(s.tree, &"wait")
	await d.wait_idle()
	await ShotUtil.press_action(s.tree, &"toggle_danger")
	if not d.ctx.hints.is_danger_map_on():
		return "f did not turn the danger map on"
	await ShotUtil.frames(s.tree, 4)
	return ""


## The farthest visible free cell, hovered.
func s_run_travel_path(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(4, 9)
	if cells.is_empty():
		return "no free cell 4-9 cells from the hero"
	await d.hover(cells[cells.size() - 1])
	var hint := d.ctx.hints.last_hint()
	if str(hint.get("chip", "")).is_empty():
		return "the hovered far cell shows no hint chip (%s)" % str(hint)
	return ""


## A Goblin two or three cells away, its cell menu opened where a right click would open it.
func s_run_cell_menu(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 3)
	if cells.is_empty():
		return "no free cell near the hero"
	var goblin := await d.spawn(GOBLIN, cells[0])
	var at := d.cell_rect(goblin.cell).get_center().floor()
	d.ctx.world_input.open_cell_menu(goblin.cell, at)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.is_context_menu_open(), 1.0):
		return "the cell menu did not open"
	await ShotUtil.frames(s.tree, 3)
	return ""


## i: the Bag tab.
func s_run_bag(s: ShotSession) -> String:
	return await _open_tab(s, &"toggle_bag", WindowManager.TAB_BAG)


## i, then the pointer on the Long Sword's bag slot.
func s_run_item_tooltip(s: ShotSession) -> String:
	return await _long_sword_tooltip(s, false)


## The Long Sword's tooltip with Shift held.
func s_run_item_compare(s: ShotSession) -> String:
	return await _long_sword_tooltip(s, true)


## c: the Stats tab.
func s_run_stats(s: ShotSession) -> String:
	return await _open_tab(s, &"toggle_character", WindowManager.TAB_STATS)


## s: the Skills tab.
func s_run_skills(s: ShotSession) -> String:
	return await _open_tab(s, &"toggle_skills", WindowManager.TAB_SKILLS)


## The move key toward the stash chest beside the hero: the bump opens the Stash tab.
func s_run_stash(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var stash := d.run.queries.known_interactable(Enums.InteractKind.STASH)
	if stash == null:
		return "no known stash chest"
	var action := d.move_action_toward(stash.cell)
	if action == &"":
		return "the stash chest is not beside the hero"
	await ShotUtil.press_action(s.tree, action)
	await d.wait_idle()
	var window := d.ctx.windows.character()
	if not await ShotUtil.until(s.tree, func() -> bool:
			return window.visible and window.current_tab() == WindowManager.TAB_STASH, 2.0):
		return "bumping the stash chest did not show the Stash tab"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## A Goblin in view, then v.
func s_run_inspect(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 4)
	if cells.is_empty():
		return "no free cell near the hero"
	await d.spawn(GOBLIN, cells[0])
	await ShotUtil.press_action(s.tree, &"inspect")
	var inspect := d.ctx.windows.inspect()
	if not await ShotUtil.until(s.tree, func() -> bool: return inspect.visible, 1.0):
		return "v did not open the Inspect window"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## i, then v: the Character window on the right and Inspect on the left (at 800×450 the dock rules may close one).
func s_run_windows_docked(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(2, 4)
	if cells.is_empty():
		return "no free cell near the hero"
	await d.spawn(GOBLIN, cells[0])
	await ShotUtil.press_action(s.tree, &"toggle_bag")
	await ShotUtil.seconds(s.tree, 0.2)
	await ShotUtil.press_action(s.tree, &"inspect")
	await ShotUtil.seconds(s.tree, 0.4)
	var open := d.ctx.windows.open_windows()
	if open.is_empty():
		return "no window is open"
	if open.size() < 2:
		s.note("only %d window open after i and v (dock rules at this canvas)" % open.size())
	return ""


## Three refused commands (Shift+R, e with nothing to use, a wall bump if one is beside the hero), then p.
func s_run_messages(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"rest")
	await ShotUtil.press_action(s.tree, &"pick_up")
	await ShotUtil.press_action(s.tree, &"descend")
	await d.wait_idle()
	await ShotUtil.press_action(s.tree, &"toggle_messages")
	var messages := d.ctx.windows.messages()
	if not await ShotUtil.until(s.tree, func() -> bool: return messages.visible, 1.0):
		return "p did not open the Messages window"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## m: the map overlay.
func s_run_map(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"toggle_map")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.windows.is_map_open(), 1.0):
		return "m did not open the map overlay"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## q: the quaff prompt.
func s_run_quaff_prompt(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"quaff")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.windows.verb_prompt() != null, 1.0):
		return "q did not open the quaff prompt"
	await ShotUtil.seconds(s.tree, 0.2)
	return ""


## Esc with nothing open: the escape menu.
func s_run_escape_menu(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"cancel")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"menu") != null, 1.0):
		return "Esc did not open the escape menu"
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## Esc, then S: the in-run settings modal.
func s_run_settings(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"cancel")
	await ShotUtil.seconds(s.tree, 0.35)
	await ShotUtil.tap_key(s.tree, KEY_S)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is SettingsScreen, 1.0):
		return "S in the escape menu did not open Settings"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## F1 in the run: Help.
func s_run_help(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"toggle_help")
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is HelpOverlay, 1.0):
		return "F1 did not open Help"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## Addition (UI_DESIGN 25.2, 25.3, milestone 13): a wandering merchant beside the hero with the encounter window open:
## three wares (the Long Sword, Ring Mail and Ring of Wizardry), the purse, a price above it.
func s_hud_encounter(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var rules := DB.config.encounters
	var encounter := Encounter.new()
	encounter.def = rules.kind_def(Enums.EncounterKind.MERCHANT)
	encounter.cell = cells[0]
	for item_id: StringName in [&"it.longsword", &"it.ringmail", &"it.ringint"]:
		var def := DB.item(item_id)
		encounter.wares.append(ItemStack.new(def, 1))
		encounter.prices.append(EncounterRoll.price_of(def, rules))
		encounter.sold.append(false)
	var prop := await d.spawn(encounter.def.template.id, cells[0])
	if prop == null:
		return "the merchant could not be placed"
	prop.encounter = encounter
	d.run.current_floor.encounter = encounter
	d.run.player.purse = 70
	var window := d.ctx.dialogs.open_encounter(prop.id)
	await ShotUtil.frames(s.tree, 3)
	return "" if window != null and window.is_open() else "the encounter window did not open"


## UI_DESIGN 26.2: the hero in front of a champion room's door (_sealed_room), and the door's window open.
func s_hud_champion_door(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var room := _sealed_room(d)
	if room == null:
		return "no rock for a champion room on this floor"
	await d.teleport(room.outside)
	var window := d.ctx.dialogs.open_champion_door(room.door_id)
	await ShotUtil.frames(s.tree, 3)
	return "" if window != null and window.is_open() else "the door's window did not open"


## UI_DESIGN 26.4: the same door opened: the room carved, the champion over its halo, its In-view row and the lines.
func s_hud_champion(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var room := _sealed_room(d)
	if room == null:
		return "no rock for a champion room on this floor"
	await d.teleport(room.outside)
	var result := d.run.submit(ChampionDoorAction.new(room.door_id))
	if not result.accepted:
		return "the door did not open: %s" % result.reason
	await ShotUtil.frames(s.tree, 3)
	d.ctx.replay.skip_to_end()
	await ShotUtil.frames(s.tree, 3)
	return "" if room.opened and room.champion_id != 0 else "no champion stands in the room"


## DECISIONS CU30 (milestone 16, step 7): the daily's floor drawn as the Lair, the hero beside the stairs: the Lair's
## floors, walls and tint, and its own stairs drawing.
func s_run_biome_lair(s: ShotSession) -> String:
	return await _in_biome(s, &"biome.lair")


## DECISIONS CU68: the same floor drawn as the Abyss: floor 1's set of its colour-shifting walls.
func s_run_biome_abyss(s: ShotSession) -> String:
	return await _in_biome(s, &"biome.abyss")


## DECISIONS CU31, CU32 (milestone 16, step 7): the hero beside the floor's decoration nearest the spawn, and a Goblin
## killed beside the hero through the rules: its blood on the floor (BloodView) and its gold, drawn by amount.
func s_run_dressing(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var deco: Entity = null
	for e: Entity in d.run.registry.live():
		if Dressing.is_decoration(e) and (deco == null
				or Dir8.chebyshev(e.cell, d.hero().cell) < Dir8.chebyshev(deco.cell, d.hero().cell)):
			deco = e
	if deco == null:
		return "no decoration on this floor"
	for dir: Vector2i in Dir8.ALL8:
		if d.run.current_floor.is_free(deco.cell + dir):
			await d.teleport(deco.cell + dir)
			break
	# An orthogonal neighbour: a diagonal bump past the decoration would cut its corner (G13).
	var cells: Array[Vector2i] = []
	for c: Vector2i in d.free_cells(1, 1):
		if c.x == d.hero().cell.x or c.y == d.hero().cell.y:
			cells.append(c)
	if cells.is_empty():
		return "no free cell beside the hero"
	var goblin := await d.spawn(GOBLIN, cells[0], 1.0)
	for _i in 6:
		if goblin == null or not goblin.is_alive():
			break
		var action := d.move_action_toward(goblin.cell)
		if action == &"":
			break
		await ShotUtil.press_action(s.tree, action)
		await ShotUtil.until(s.tree, func() -> bool: return not d.ctx.replay.is_busy(), 3.0)
	if goblin != null and goblin.is_alive():
		return "the Goblin did not die"
	await ShotUtil.frames(s.tree, 3)
	return "" if not d.ctx.world.blood().cells().is_empty() else "no blood was drawn"


## DECISIONS FR2 (milestone 19, step 1): the Bare tier (a random run whose first floor is the Ice Caves).
func s_rooms_bare(s: ShotSession) -> String:
	return await _fullest_room(s, 2, &"biome.ice")


## The Sparse tier (the Snake Pit).
func s_rooms_sparse(s: ShotSession) -> String:
	return await _fullest_room(s, 5, &"biome.snake")


## The Furnished tier and its colonnades (the Marble Halls).
func s_rooms_furnished(s: ShotSession) -> String:
	return await _fullest_room(s, 3, &"biome.temple")


## The Dense tier and its clumps (the Lair).
func s_rooms_dense(s: ShotSession) -> String:
	return await _fullest_room(s, 11, &"biome.lair")


## The Overgrown tier and its clumps (the Verdant Grove).
func s_rooms_overgrown(s: ShotSession) -> String:
	return await _fullest_room(s, 4, &"biome.grove")


## A trap of the floor spotted by the rules (FR9): the hero, sneaking, moved to a free cell two cells from it in sight.
func s_traps_found(s: ShotSession) -> String:
	var spotted := await _spot_trap(s)
	return String(spotted.get("failure", ""))


## The same trap left behind: the hero moved out of its sight but within the screen, so it shows dimmed in the fog.
func s_traps_fog(s: ShotSession) -> String:
	var spotted := await _spot_trap(s)
	if spotted.has("failure"):
		return String(spotted["failure"])
	var d: ShotDungeon = spotted["d"]
	var trap: Trap = spotted["trap"]
	var dfloor := d.run.current_floor
	for y in range(trap.cell.y - 5, trap.cell.y + 6):
		for x in range(trap.cell.x - 8, trap.cell.x + 9):
			var c := Vector2i(x, y)
			if Dir8.chebyshev(c, trap.cell) < 4 or not dfloor.is_free(c) or dfloor.traps.has_cell(c) \
					or LineOfSight.visible(dfloor, c, trap.cell):
				continue
			await d.teleport(c)
			if not dfloor.is_visible(trap.cell):
				s.note("the trap at %s, the hero at %s" % [trap.cell, c])
				return ""
	return "no cell near the trap out of its sight"


## The hover over the found trap (its tooltip at once).
func s_traps_hover(s: ShotSession) -> String:
	var spotted := await _spot_trap(s)
	if spotted.has("failure"):
		return String(spotted["failure"])
	var d: ShotDungeon = spotted["d"]
	var trap: Trap = spotted["trap"]
	s.set_setting(Settings.TOOLTIP_DELAY, 0.0)
	await d.hover(trap.cell)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 1.0):
		return "no tooltip over the found trap"
	await ShotUtil.frames(s.tree, 3)
	return ""


## The five kinds laid in a row near the hero and found (setup outside the rules: TrapRoll.put, Traps.find).
func s_traps_kinds(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	var first := d.find_pattern(offsets, 2, 4)
	if first == DungeonView.NO_CELL:
		return "no row of five free cells near the hero"
	var dfloor := d.run.current_floor
	var rules := DB.config.traps
	for i in rules.kinds.size():
		var trap := TrapRoll.put(d.run, dfloor, rules.kinds[i], first + Vector2i(i, 0))
		if trap == null:
			return "no trap laid at %s" % (first + Vector2i(i, 0))
		Traps.find(d.run, dfloor, trap)
	d.run.update_fov()
	await d.flush()
	await ShotUtil.frames(s.tree, 3)
	return ""


# Starts the shots' run, finds a hidden trap of its first floor with a free cell two cells from it in its sight, and
# moves the sneaking hero there (setup outside the rules), so the field of view's spotting finds it (FR9). Returns
# {"d": the dungeon, "trap": the trap} or {"failure": why}.
func _spot_trap(s: ShotSession) -> Dictionary:
	var d := await _ready_dungeon(s)
	if d == null:
		return {"failure": s.failure}
	var dfloor := d.run.current_floor
	for trap: Trap in dfloor.traps.hidden():
		for y in range(trap.cell.y - 2, trap.cell.y + 3):
			for x in range(trap.cell.x - 2, trap.cell.x + 3):
				var c := Vector2i(x, y)
				if Dir8.chebyshev(c, trap.cell) != 2 or not dfloor.is_free(c) or dfloor.traps.has_cell(c) \
						or not LineOfSight.visible(dfloor, c, trap.cell):
					continue
				d.run.set_sneaking(true)
				await d.teleport(c)
				if not trap.found:
					return {"failure": "the sneaking hero at %s did not spot the trap at %s" % [c, trap.cell]}
				s.note("%s at %s, the hero at %s" % [trap.def.id, trap.cell, c])
				return {"d": d, "trap": trap}
	return {"failure": "no hidden trap with a free cell two cells from it in sight"}


# Starts the random run of [param run_seed] (its first floor's default biome must be [param biome_id]) and moves the
# hero (setup outside the rules) to the free cell nearest the centre of the room of that biome holding the most
# decorations (never room 0), so the room shows whole around the hero.
func _fullest_room(s: ShotSession, run_seed: int, biome_id: StringName) -> String:
	var selection := RunSelection.make(ShotFixture.HERO, DB.config.default_run.id, run_seed, Enums.DungeonKind.RANDOM)
	var d := await s.dungeon(0.0, selection)
	if d == null:
		return s.failure
	await d.wait_banner_gone()
	var dfloor := d.run.current_floor
	if dfloor.biomes.is_empty() or dfloor.biomes[0].id != biome_id:
		return "seed %d's first floor is not %s" % [run_seed, biome_id]
	var counts := {}
	for e: Entity in d.run.registry.live():
		if Dressing.is_decoration(e):
			var room := dfloor.room_at(e.cell)
			counts[room] = int(counts.get(room, 0)) + 1
	var best := -1
	for i in range(1, dfloor.rooms.size()):
		if dfloor.biome_at(RawMap.room_center(dfloor.rooms[i])) != dfloor.biomes[0]:
			continue
		if best < 0 or int(counts.get(i, 0)) > int(counts.get(best, 0)):
			best = i
	if best < 0 or int(counts.get(best, 0)) == 0:
		return "no decorated room of %s" % biome_id
	var room_rect := dfloor.rooms[best]
	var centre := RawMap.room_center(room_rect)
	var target := DungeonView.NO_CELL
	for y in range(room_rect.position.y, room_rect.end.y):
		for x in range(room_rect.position.x, room_rect.end.x):
			var c := Vector2i(x, y)
			if dfloor.is_free(c) and (target == DungeonView.NO_CELL
					or Dir8.chebyshev(c, centre) < Dir8.chebyshev(target, centre)):
				target = c
	if target == DungeonView.NO_CELL:
		return "no free cell in the room"
	await d.teleport(target)
	s.note("%s: room %d, %d decorations on %d cells" % [biome_id, best, int(counts[best]),
		room_rect.size.x * room_rect.size.y])
	await ShotUtil.frames(s.tree, 3)
	return ""


# Redraws the started floor as [param biome_id] (setup outside the rules: only the floor's default biome changes, which
# the view reads; its terrain and entities were already built) and moves the hero beside the stairs.
func _in_biome(s: ShotSession, biome_id: StringName) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var biome := DB.get_def(biome_id) as BiomeDef
	var dfloor := d.run.current_floor
	if biome == null or dfloor.biomes.is_empty():
		return "no biome %s or no floor biome to replace" % biome_id
	dfloor.biomes[0] = biome
	d.ctx.world.redraw_terrain(dfloor)
	d.ctx.world.apply_biome_tint()
	for view: EntityView in d.ctx.world.views():
		var look := DungeonView.biome_look(d.run.registry.find_any(view.entity_id), dfloor)
		if look != null:
			view.set_base_look(look)
	if dfloor.has_stairs:
		for dir: Vector2i in Dir8.ALL8:
			var c := dfloor.stairs + dir
			if dfloor.is_free(c):
				await d.teleport(c)
				break
	await ShotUtil.frames(s.tree, 3)
	return ""


# The floor's own champion room, else an Ogre Champion's (Vampiric, Thorny) sealed in the rock nearest the hero (a 4×4
# room, else a 3×3); null when the floor has no rock for one.
func _sealed_room(d: ShotDungeon) -> ChampionRoom:
	var dfloor := d.run.current_floor
	if dfloor.champion != null:
		return dfloor.champion
	var sites := ChampionRoll.sites(dfloor, Vector2i(4, 4))
	if sites.is_empty():
		sites = ChampionRoll.sites(dfloor, Vector2i(3, 3))
	if sites.is_empty():
		return null
	var best: Dictionary = sites[0]
	for site: Dictionary in sites:
		if Dir8.chebyshev(site["outside"], d.hero().cell) < Dir8.chebyshev(best["outside"], d.hero().cell):
			best = site
	var room := ChampionRoom.new()
	room.floor_index = dfloor.index
	room.interior = best["interior"]
	room.door = best["door"]
	room.outside = best["outside"]
	room.template = DB.get_def(&"enemy.ogre2") as EntityTemplate
	room.powers.append(DB.get_def(&"power.vampiric") as ChampionPowerDef)
	room.powers.append(DB.get_def(&"power.thorny") as ChampionPowerDef)
	room.hoard = ItemStack.new(DB.item(&"it.amuletvig"), 1)
	room.gold = DB.config.champions.gold_for(dfloor.index)
	ChampionRoll.place(d.run, dfloor, room)
	return room


## The leave key: the hero walks onto the exit door beside it and the leave dialog opens.
func s_run_leave_dialog(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var presses := await d.open_leave_dialog()
	if presses == 0:
		return "the leave key did not open the leave dialog"
	if presses > 1:
		s.note(("the leave key had to be pressed %d times (the travel onto the door stopped when a hostile came "
				+ "into view)") % presses)
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## i, then the bag's own drop command on the Wand of Fireball (rare): the confirmation dialog.
func s_run_drop_confirm(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"toggle_bag")
	await ShotUtil.seconds(s.tree, 0.2)
	var slot := d.bag_slot_of(&"item.wandfireball")
	if slot < 0:
		return "the Wand of Fireball is not in the bag"
	var view := d.ctx.windows.character().bag_tab().grid().slot(slot)
	var stack := d.hero().inventory.stack_at(slot)
	ItemCommands.drop(d.ctx, stack.uid, false, view)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is GameDialog, 1.0):
		return "dropping the rare wand asked nothing (Confirm rare drops is on by default)"
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## Shift+R at full health and mana: the refusal's toast.
func s_run_toast(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"rest")
	if not await ShotUtil.until(s.tree, func() -> bool: return not Overlay.toast_stack().toasts().is_empty(), 1.0):
		return "the refused rest showed no toast"
	await ShotUtil.seconds(s.tree, 0.4)
	return ""


## Tips on (and forgotten): the first tip after the opening.
func s_run_tip(s: ShotSession) -> String:
	s.set_setting(Settings.SHOW_TIPS, true)
	Settings.reset_tips()
	var d := await s.dungeon()
	if d == null:
		return s.failure
	var has_tip := func() -> bool:
		for view: ToastView in Overlay.toast_stack().toasts():
			if view.tone == &"tip":
				return true
		return false
	if not await ShotUtil.until(s.tree, has_tip, 8.0):
		return "no tip toast within 8 s of the start"
	await ShotUtil.seconds(s.tree, 0.4)
	return ""


## 2 (Frost Bolt), then the aim moved seven cells east: whatever refuses the cast shows on line 3 and the card.
func s_run_target_out_of_range(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"hotbar_2")
	if not d.ctx.targeting.is_active():
		return "2 did not open Frost Bolt's targeting"
	for _i in 7:
		await ShotUtil.press_action(s.tree, &"move_e")
	var preview := d.ctx.targeting.preview()
	if preview != null and preview.valid:
		s.note("the aim seven cells east is still valid")
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## A Goblin in view; the pointer rests on its In-view row.
func s_run_inview_tooltip(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(3, 4)
	if cells.is_empty():
		return "no free cell 3-4 cells from the hero"
	await d.spawn(GOBLIN, cells[0])
	var rows := d.ctx.hud.in_view().rows()
	if rows.is_empty():
		return "the In-view list has no row"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(rows[0]))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the In-view row"
	await ShotUtil.frames(s.tree, 3)
	return ""


## c, then Down: the keyboard cursor on Dexterity shows its breakdown at once.
func s_run_stats_tooltip(s: ShotSession) -> String:
	var opened := await _open_tab(s, &"toggle_character", WindowManager.TAB_STATS)
	if not opened.is_empty():
		return opened
	await ShotUtil.press_action(s.tree, &"move_s")
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 1.0):
		return "Down on the Stats tab showed no tooltip"
	await ShotUtil.frames(s.tree, 3)
	return ""


## Milestone 17 (UI_DESIGN 29.1, 29.6): the Stats tab with every row filled: the hero gets Armour, Evasion, Crit
## Chance, Crit Damage, Spell Power, Health Regen, Sneak Damage, Gold Find, a Poison resistance and a Holy weakness (as
## gear and races will give them), is Guarded, has two points to spend and plans one on Strength (Right on the first
## row).
func s_stats_tab_five(s: ShotSession) -> String:
	var opened := await _open_tab(s, &"toggle_character", WindowManager.TAB_STATS)
	if not opened.is_empty():
		return opened
	var ctx := _context(s)
	var hero := ctx.run.player
	var game := ctx.run.game
	for pair: Array in [[game.stat_armour, 3.0], [game.stat_evasion, 0.08], [game.stat_crit, 0.04],
			[game.stat_crit_damage, 0.5], [game.stat_spell_power, 2.0], [game.stat_hp_regen, 2.0],
			[game.stat_sneak, 0.25], [game.stat_gold_find, 0.1]]:
		hero.stats.stat(pair[0] as StatDef).add_modifier(StatModifier.new(float(pair[1])))
	hero.stats.resistance_stat(DB.get_def(&"element.poison") as ElementDef).add_modifier(StatModifier.new(0.2))
	hero.stats.resistance_stat(DB.get_def(&"element.holy") as ElementDef).add_modifier(StatModifier.new(-0.1))
	hero.conditions.apply(DB.get_def(&"cond.shield") as ConditionDef, 3, hero.id)
	ctx.run.profile.skill_points = 2
	ctx.windows.refresh_all()
	await ShotUtil.press_action(s.tree, &"move_e")
	await ShotUtil.frames(s.tree, 3)
	return ""


## s, then the pointer on the Frost Bolt row.
func s_run_skill_tooltip(s: ShotSession) -> String:
	var opened := await _open_tab(s, &"toggle_skills", WindowManager.TAB_SKILLS)
	if not opened.is_empty():
		return opened
	var tab := _context(s).windows.character().skills_tab()
	var index := -1
	var skills := tab.listed_skills()
	for i in skills.size():
		if skills[i] != null and skills[i].id == &"skill.frostbolt":
			index = i
	if index < 0:
		return "Frost Bolt is not listed"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(tab.row_view(index)))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the Frost Bolt row"
	await ShotUtil.frames(s.tree, 3)
	return ""


## i, then a right click on the Stale Bread.
func s_run_bag_menu(s: ShotSession) -> String:
	var view := await _bag_slot_view(s, &"it.bread")
	if view == null:
		return s.failure
	await ShotUtil.click(s.tree, ShotUtil.centre_of(view), MOUSE_BUTTON_RIGHT)
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.is_context_menu_open(), 1.0):
		return "a right click on the bread opened no menu"
	await ShotUtil.frames(s.tree, 3)
	return ""


## i, the keyboard cursor on the Stale Bread, then the split key.
func s_run_split_picker(s: ShotSession) -> String:
	var view := await _bag_slot_view(s, &"it.bread")
	if view == null:
		return s.failure
	var ctx := _context(s)
	var bag_tab := ctx.windows.character().bag_tab()
	var slot := -1
	var bag := ctx.player().inventory
	for i in bag.capacity:
		if bag.stack_at(i) != null and bag.stack_at(i).def.id == &"it.bread":
			slot = i
	bag_tab.set_cursor(Vector2i(2 + slot % 5, floori(slot / 5.0)))
	if bag_tab.cursor_bag_slot() != slot:
		ItemCommands.split(ctx, slot)
		s.note("the bag cursor could not be put on slot %d; the split was asked through ItemCommands.split" % slot)
	else:
		await ShotUtil.press_action(s.tree, &"slot_split")
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.top_modal() is QuantityPicker, 1.0):
		return "splitting the bread opened no quantity picker"
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


## 4 (Guard on the hero), then Poisoned ×2 applied by the condition service; the pointer on the first chip.
func s_run_conditions(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"hotbar_4")
	await d.wait_idle()
	var poison := DB.get_def(&"cond.poisoned") as ConditionDef
	if poison == null:
		return "no Poisoned condition in the content"
	d.hero().conditions.apply(poison, 2, 0)
	await d.flush()
	d.ctx.hud.refresh()
	await ShotUtil.frames(s.tree, 2)
	var chips := d.ctx.hud.sidebar().conditions().chips()
	if chips.is_empty():
		return "the conditions row shows no chip"
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(chips[0]))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the condition chip"
	await ShotUtil.frames(s.tree, 3)
	return ""


## Esc, then A: the abandon dialog.
func s_run_abandon_dialog(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"cancel")
	await ShotUtil.seconds(s.tree, 0.35)
	await ShotUtil.tap_key(s.tree, KEY_A)
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"abandon") != null, 1.0):
		return "A in the escape menu did not open the abandon dialog"
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## The quit dialog the window's close request opens during a run (RunDialogs.open_quit).
func s_run_quit_dialog(s: ShotSession) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	d.ctx.dialogs.open_quit()
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"quit") != null, 1.0):
		return "the quit dialog did not open"
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## The hero put on the stairs; > with Confirm descending set to Always.
func s_run_descend_prompt(s: ShotSession) -> String:
	var d := await _on_stairs(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 1.0):
		return "> on the stairs did not open the descend prompt"
	await ShotUtil.seconds(s.tree, 0.35)
	return ""


## The descend prompt confirmed: floor 2 and its banner.
func s_run_floor2(s: ShotSession) -> String:
	var d := await _on_stairs(s)
	if d == null:
		return s.failure
	var entered: Array[int] = [0]
	d.ctx.replay.floor_entered.connect(func(_index: int) -> void: entered[0] += 1)
	await ShotUtil.press_action(s.tree, &"descend")
	if not await ShotUtil.until(s.tree, func() -> bool: return d.ctx.dialogs.dialog_of(&"descend") != null, 1.0):
		return "> on the stairs did not open the descend prompt"
	await ShotUtil.seconds(s.tree, 0.35)
	await ShotUtil.tap_key(s.tree, KEY_ENTER)
	if not await ShotUtil.until(s.tree, func() -> bool: return entered[0] > 0, 6.0):
		return "the floor-2 replay never finished (floor %d)" % d.run.floor_index
	await ShotUtil.seconds(s.tree, 0.5)
	return ""


## Three Goblins in a row, Fireball confirmed at the normal replay speed; the capture follows the first damage number
## by 0.15 s.
func s_run_combat_texts(s: ShotSession) -> String:
	var d := await _ready_dungeon(s, 1.0)
	if d == null:
		return s.failure
	if await _goblin_row(s, d, 3) == DungeonView.NO_CELL:
		return "no row of three free cells 3-5 cells from the hero"
	await ShotUtil.press_action(s.tree, &"hotbar_1")
	if not d.ctx.targeting.is_active():
		return "1 did not open Fireball's targeting"
	var numbers: Array[int] = [0]
	d.ctx.replay.event_played.connect(func(ev: VisualEvent) -> void:
		if ev.kind == Enums.VisualKind.NUMBER:
			numbers[0] += 1)
	await ShotUtil.seconds(s.tree, 0.3)
	await ShotUtil.press_action(s.tree, &"confirm")
	if not await ShotUtil.until(s.tree, func() -> bool: return numbers[0] > 0, 4.0):
		return "no damage number played after the cast"
	await ShotUtil.seconds(s.tree, 0.15)
	s.blink_period = 0.0
	return ""


## The hero one kill from the next level; a bump kills a 1-HP Giant Bat at the normal speed; the capture follows the
## LEVEL_UP event by 0.3 s.
func s_run_level_up(s: ShotSession) -> String:
	var d := await _ready_dungeon(s, 1.0)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var bat := await d.spawn(&"enemy.bat", cells[0], 1.0)
	d.run.profile.xp = maxi(0, d.run.experience.xp_for_next() - 1)
	var levels: Array[int] = [0]
	d.ctx.replay.event_played.connect(func(ev: VisualEvent) -> void:
		if ev.kind == Enums.VisualKind.LEVEL_UP:
			levels[0] += 1)
	for _i in 6:
		if levels[0] > 0 or bat == null or not bat.is_alive():
			break
		var action := d.move_action_toward(bat.cell)
		if action == &"":
			break
		await ShotUtil.press_action(s.tree, action)
		await ShotUtil.until(s.tree, func() -> bool: return levels[0] > 0 or not d.ctx.replay.is_busy(), 3.0)
	if not await ShotUtil.until(s.tree, func() -> bool: return levels[0] > 0, 3.0):
		return "no LEVEL_UP played (the bat %s)" % ("lives" if bat != null and bat.is_alive() else "died")
	await ShotUtil.seconds(s.tree, 0.3)
	s.blink_period = 0.0
	return ""


## A Goblin beside the hero at 1 HP; waits until it strikes; the capture follows the curtain to about 25 % opacity.
func s_run_death(s: ShotSession) -> String:
	var d := await _ready_dungeon(s, 1.0)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	await d.spawn(GOBLIN, cells[0])
	await d.set_hp(d.hero(), 1.0)
	await d.wait_rounds_until(func() -> bool: return d.run.ended, 12)
	if not d.run.ended:
		return "the Goblin never killed the hero in 12 rounds"
	var curtain := d.scene.get_node("%CurtainRect") as ColorRect
	if not await ShotUtil.until(s.tree, func() -> bool: return curtain.visible and curtain.color.a >= 0.25, 8.0):
		return "the death darkening never reached 25 percent"
	s.blink_period = 0.0
	return ""


# --- Helpers --------------------------------------------------------------------------------------------------------


# The daily started at [param speed], once its floor banner has faded; null on failure.
func _ready_dungeon(s: ShotSession, speed: float = 0.0) -> ShotDungeon:
	var d := await s.dungeon(speed)
	if d == null:
		return null
	await d.wait_banner_gone()
	return d


# Spawns [param count] Goblins in a horizontal row 3-5 cells from the hero (the second one at 5 HP); returns the first
# cell, or (-1, -1).
func _goblin_row(_s: ShotSession, d: ShotDungeon, count: int) -> Vector2i:
	var offsets: Array[Vector2i] = []
	for i in range(1, count):
		offsets.append(Vector2i(i, 0))
	var first := d.find_pattern(offsets, 3, 5)
	if first == DungeonView.NO_CELL:
		offsets.clear()
		for i in range(1, count):
			offsets.append(Vector2i(0, i))
		first = d.find_pattern(offsets, 3, 5)
	if first == DungeonView.NO_CELL:
		return first
	var step := offsets[0]
	for i in count:
		await d.spawn(GOBLIN, first + step * i, 5.0 if i == 1 else -1.0)
	return first


# The context of the dungeon scene the state built (the stage's first child).
func _context(s: ShotSession) -> DungeonContext:
	var scene := s.stage.get_child(0) as DungeonScene if s.stage.get_child_count() > 0 else null
	return scene.context if scene != null else null


# i, then the bag slot view holding [param item_id]; null (with s.failure) when it is not there.
func _bag_slot_view(s: ShotSession, item_id: StringName) -> SlotView:
	var opened := await _open_tab(s, &"toggle_bag", WindowManager.TAB_BAG)
	if not opened.is_empty():
		s.failure = opened
		return null
	var ctx := _context(s)
	var bag := ctx.player().inventory
	for i in bag.capacity:
		var stack := bag.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == item_id:
			return ctx.windows.character().bag_tab().grid().slot(i)
	s.failure = "%s is not in the bag" % item_id
	return null


# The daily with the hero put on the stairs down and Confirm descending set to Always; null on failure.
func _on_stairs(s: ShotSession) -> ShotDungeon:
	s.set_setting(Settings.CONFIRM_DESCEND, Settings.CONFIRM_DESCEND_ALWAYS)
	var d := await _ready_dungeon(s)
	if d == null:
		return null
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		s.failure = "no stairs on floor 1"
		return null
	await d.teleport(stairs.cell)
	s.note("the hero was put on the stairs (%d, %d) by the harness" % [stairs.cell.x, stairs.cell.y])
	return d


# A key that toggles the Character window on [param tab].
func _open_tab(s: ShotSession, action: StringName, tab: StringName) -> String:
	var d := await _ready_dungeon(s)
	if d == null:
		return s.failure
	await ShotUtil.press_action(s.tree, action)
	var window := d.ctx.windows.character()
	if not await ShotUtil.until(s.tree, func() -> bool: return window.visible and window.current_tab() == tab, 1.0):
		return "%s did not show the %s tab" % [action, tab]
	await ShotUtil.seconds(s.tree, 0.3)
	return ""


# i, the pointer over the Long Sword's slot, its tooltip; with [param shift] Shift is held for the comparison panel.
func _long_sword_tooltip(s: ShotSession, shift: bool) -> String:
	var opened := await _open_tab(s, &"toggle_bag", WindowManager.TAB_BAG)
	if not opened.is_empty():
		return opened
	var scene := s.stage.get_child(0) as DungeonScene
	var ctx := scene.context
	var slot := -1
	var bag := ctx.player().inventory
	for i in bag.capacity:
		var stack := bag.stack_at(i)
		if stack != null and stack.def != null and stack.def.id == &"it.longsword":
			slot = i
	if slot < 0:
		return "the Long Sword is not in the bag"
	var view := ctx.windows.character().bag_tab().grid().slot(slot)
	await ShotUtil.mouse_glide(s.tree, ShotUtil.centre_of(view))
	if not await ShotUtil.until(s.tree, func() -> bool: return Overlay.tooltips().is_showing(), 2.0):
		return "no tooltip over the Long Sword's slot"
	if shift:
		await s.hold(KEY_SHIFT)
		var compare := Overlay.tooltips().compare_view()
		if not await ShotUtil.until(s.tree, func() -> bool: return compare != null and compare.visible, 1.0):
			return "holding Shift showed no comparison panel"
	await ShotUtil.frames(s.tree, 3)
	return ""
