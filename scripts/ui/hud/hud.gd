class_name Hud
extends CanvasLayer
## The dungeon HUD on CanvasLayer 10 (UI_DESIGN 2.3, 2.4, 3; ARCHITECTURE §10.2): the 240-px sidebar (S1-S18) and the
## map-area elements (floor banner, feature chip, edge arrows, target card, and the world drop zone: M4's DropZone)
## placed from the free rect. It shows the replayed picture, not the simulation: values change on
## ReplayPlayer.event_played and are reconciled to the run once the replay has caught up; free commands refresh it at
## once. Root of scenes/ui/hud/hud.tscn, instanced by dungeon.tscn as Hud. Every control is FOCUS_NONE.
##
## The replayed picture (FILE_MANIFEST contract 6): the hero's HP and mana follow the replayed HP and MANA events, the
## conditions row the CONDITIONS events, the log the LOG events (alert lines of enemies the replay does not show are
## dropped; a bag-full line is toasted as well, 4.9), the hero's PICKUP events play the pickup or coin cue (8.6), the
## XP bar and the level line the "+N XP" popups and LEVEL_UP beats (4.22); the turn counter and the hotbar
## cooldowns move on when a round's replay ends; everything is reconciled to the simulation when the replay has caught
## up (ReplayPlayer.caught_up), and the In-view list and the threat parts also at each batch's end while more batches
## wait (a chained walk never catches up until it stops). Free commands (RunSession.message_logged, profile_changed at
## idle, bag changes at idle) show at once. Without a replay (tests, tools) the HUD refreshes on every round_resolved.
##
## Addition (milestone 20 step 4; DECISIONS JU11; ARCHITECTURE §39.5; UI_DESIGN 32.6): flights to the HUD. The HUD
## lends the world its targets ([method fly_target]: the gold row, the Bag button, the XP bar). While the replay's
## coins or XP orbs fly (ReplayPlayer.flight_started), the gold row and the XP bar keep showing the value without
## them; when they land (flight_landed) the gold row counts up, the XP bar fills and its numbers count, an item's
## landing bumps the Bag button. The run already holds the true values (a save or a quit never waits), shown_state()
## keeps the replay's picture, and every value still in the air is shown at the latest when the next batch starts.
##
## Addition (milestone 21 step 5; DECISIONS MJ8; UI_DESIGN 33.6): a won bout's banner opens in stages
## ([method open_victory]) for the victory sequence; [method show_victory] keeps the short form (the Instant speed).

## Proposed addition: The sidebar's width (UI_DESIGN 2.3).
const SIDEBAR_WIDTH := 240
## Proposed addition: The feature chip's distance from the canvas bottom.
const CHIP_BOTTOM := 8
## Proposed addition: The bottom toast's distance from the canvas bottom with the feature chip showing (H - 37).
const TOAST_BOTTOM_CHIP := 37
## Proposed addition: The bottom toast's distance from the canvas bottom without the chip (H - 16).
const TOAST_BOTTOM := 16
## Proposed addition: Below this free-rect width toasts centre in the map area (3.4): a toast is at least
## ToastStack.MIN_WIDTH (120) wide with 8 px on each side. A free rect at least this wide keeps them, narrower toasts
## wrapping, so they never cover a docked window (wave 5: 240 put them over the Character window at 800×450).
const TOAST_MIN_FREE := 136
## Addition: In the map-area fallback, the bottom toast's lowest edge (H - 4), used to clear the docked windows.
const TOAST_BOTTOM_LOW := 4
## Addition: The room the map-area fallback keeps under the lowest docked window when the canvas allows it: a 4-px gap
## and three one-line toasts (21 px each) with their two 4-px gaps.
const TOAST_ROOM := 75
## Addition: The feature chip during a stash session while the Stash tab is not showing: its click shows the tab, free.
const STASH_SHOW_TEXT := "Show the stash"
## Addition: The key of [method feature_for]'s result that marks the open stash session's feature.
const FEATURE_STASH_OPEN := "stash_open"
## Proposed addition: The look-mode caption (7.12), built from the live keys.
const LOOK_CAPTION := "Look%s%s next%s%s details%s%s go%sEsc done"
## Proposed addition: The look-mode caption that fits the 224-px caption row with the default keys ("LOOK · TAB NEXT
## · V INFO · ENTER GO · ESC", 205 px in the micro font; 7.12's own wording is 248 px and lost "ESC DONE").
const LOOK_CAPTION_SHORT := "Look%s%s next%s%s info%s%s go%sEsc"
## Proposed addition: The shortest look-mode caption (long rebound keys): LOOK_CAPTION_SHORT without "LOOK · ".
const LOOK_CAPTION_KEYS := "%s next%s%s info%s%s go%sEsc"

var _ctx: DungeonContext = null
var _free_rect: Rect2 = Rect2()
var _free_is_map: bool = true
var _shown_round: int = 0
var _shown_level: int = 1
var _shown_xp: int = 0
var _shown_floor: int = 0
var _batch: VisualBatch = null
var _pending_level_ups: int = 0
var _aiming: bool = false
var _looking: bool = false
var _hovered_slot: int = -1
var _known_skills: Dictionary[String, bool] = {}
var _view_cells: Rect2 = Rect2()
var _feature: Dictionary = {}
var _stash_tab_shown: bool = false

@onready var _root: Control = %Root
@onready var _map_area: Control = %MapArea
@onready var _drop_zone: DropZone = %WorldDropZone
@onready var _edge_arrows: EdgeArrows = %EdgeArrows
@onready var _target_card: TargetCard = %TargetCard
@onready var _banner: FloorBanner = %FloorBanner
@onready var _chip: FeatureChip = %FeatureChip
@onready var _sidebar: Sidebar = %Sidebar
@onready var _tips: Tips = %Tips
# Addition (UI_DESIGN 15.5): the bout strip over the map, made in bind for a bout (null otherwise).
var _bout_strip: BoutStrip = null
# Addition (DECISIONS JU9): the low-health heartbeat, made on first use.
var _heartbeat: HeartbeatLoop = null
# Addition (DECISIONS JU11): the flights to the HUD still in the air, by flight id ({"kind", "amount", "held"}), and
# the XP they hold back from the bar.
var _flights: Dictionary[int, Dictionary] = {}
var _held_xp: int = 0


func _ready() -> void:
	_drop_zone.drop_filter = _world_drop_filter
	_drop_zone.dropped.connect(_on_world_dropped)
	_drop_zone.drop_refused.connect(_on_world_drop_refused)
	_chip.activated.connect(_on_feature_activated)
	_chip.content_changed.connect(_place_map_elements)
	get_viewport().size_changed.connect(_on_canvas_resized)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_free_rect = map_area_rect()


func _exit_tree() -> void:
	if Overlay != null:
		Overlay.set_toast_region(Rect2())
		Overlay.set_modal_region(Rect2())


func _process(_delta: float) -> void:
	_update_view_rect()
	var stash_tab := _stash_tab_showing()
	if stash_tab != _stash_tab_shown:
		_stash_tab_shown = stash_tab
		_apply_feature()


## Proposed: Binds every part and connects to what the HUD follows: ReplayPlayer (event_played, batch_finished,
## busy_changed, floor_entered), RunSession (message_logged, profile_changed, stash_changed), Targeting, LookMode,
## PlayerInput (buffer_changed) and Travel (status_changed). DungeonScene calls it after RunSession.start().
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	if ctx == null or ctx.run == null:
		return
	if ctx.hud == null:
		ctx.hud = self
	if ctx.messages == null:
		ctx.messages = MessageLog.new()
	if ctx.hotbar == null:
		ctx.hotbar = HotbarModel.new()
		ctx.hotbar.load_from(ctx.run.profile, ctx.run)
	ctx.hotbar.bind_profile(ctx.run.profile, not ctx.dev_run)
	_sync_shown_from_run()
	var run := ctx.run
	_link(run.message_logged, _on_message_logged)
	_link(run.profile_changed, _on_profile_changed)
	_link(run.sneak_changed, _on_sneak_changed)
	if _sidebar != null:
		_link(_sidebar.party().character_requested, _on_member_character)
		_link(_sidebar.party().orders_requested, _on_member_orders)
	if run.player != null and run.player.inventory != null:
		_link(run.player.inventory.changed, _on_bag_changed)
	if ctx.replay != null:
		_link(ctx.replay.event_played, _on_event_played)
		_link(ctx.replay.batch_started, _on_batch_started)
		_link(ctx.replay.batch_finished, _on_batch_finished)
		_link(ctx.replay.caught_up, refresh)
		_link(ctx.replay.floor_entered, _on_floor_entered)
		_link(ctx.replay.busy_changed, _on_busy_changed)
		# Milestone 20 step 4 (DECISIONS JU11): the flights to the HUD.
		_link(ctx.replay.flight_started, _on_flight_started)
		_link(ctx.replay.flight_landed, _on_flight_landed)
	else:
		_link(run.round_resolved, _on_round_resolved_without_replay)
	# Milestone 20 step 3 (DECISIONS JU9): the low-health vignette breathes with the heartbeat.
	if ctx.world != null and is_instance_valid(ctx.world) and ctx.world.screen_fx() != null:
		var screen := ctx.world.screen_fx()
		_link(heartbeat().rate_changed, screen.set_low_health)
		_link(heartbeat().beat_played, screen.breathe)
	# Milestone 20 step 4 (DECISIONS JU11): the world's flights land on the HUD's targets.
	if ctx.world != null and is_instance_valid(ctx.world):
		ctx.world.set_fly_targets(fly_target)
	if ctx.targeting != null:
		_link(ctx.targeting.targeting_started, _on_targeting_started)
		_link(ctx.targeting.preview_changed, _on_preview_changed)
		_link(ctx.targeting.targeting_ended, _on_targeting_ended)
		_link(ctx.targeting.confirm_refused, _on_confirm_refused)
	if ctx.look != null:
		_link(ctx.look.look_started, _on_look_started)
		_link(ctx.look.look_moved, _on_look_moved)
		_link(ctx.look.look_ended, _on_look_ended)
	if ctx.input != null:
		_link(ctx.input.buffer_changed, _on_buffer_changed)
	if ctx.travel != null:
		_link(ctx.travel.status_changed, _on_travel_status)
	_sidebar.bind(ctx)
	_edge_arrows.bind(ctx)
	_target_card.bind(ctx)
	_link(_sidebar.hotbar().slot_hovered, _on_slot_hovered)
	_link(_sidebar.in_view().row_clicked, _on_row_clicked)
	_link(_sidebar.in_view().row_double_clicked, _on_row_double_clicked)
	_link(_sidebar.minimap().travel_requested, _on_minimap_travel)
	_link(_sidebar.minimap().map_requested, _on_command.bind(CommandButtons.COMMAND_MAP))
	_link(_sidebar.log_view().messages_requested, _on_messages_requested)
	_link(_sidebar.commands().command_pressed, _on_command)
	_remember_skills(false)
	_tips.bind(ctx)
	if run.is_bout() and _bout_strip == null and _map_area != null:
		_bout_strip = BoutStrip.new()
		_bout_strip.name = "BoutStrip"
		_map_area.add_child(_bout_strip)
	if _free_is_map:
		_free_rect = map_area_rect()
	set_free_rect(_free_rect)
	refresh()
	_update_caption()


## Proposed: Places the floor banner, the feature chip, the toasts (Overlay.set_toast_region) and the edge arrows in
## [param rect] (canvas coordinates) and keeps the Overlay's modal region on the map area (UI_DESIGN 2.3, 3.4).
func set_free_rect(rect: Rect2) -> void:
	_free_rect = rect if rect.has_area() else map_area_rect()
	_free_is_map = _free_rect.is_equal_approx(map_area_rect())
	Overlay.set_modal_region(map_area_rect())
	_place_map_elements()


## Proposed addition: The free rect in use (canvas coordinates).
func free_rect() -> Rect2:
	return _free_rect


## Proposed: The full-height Control left of the sidebar (offset_right -240) that map-area elements anchor to.
func map_area() -> Control:
	return _map_area


## Addition (UI_DESIGN 15.5): the bout strip (null off a bout).
func bout_strip() -> BoutStrip:
	return _bout_strip


## Addition (DECISIONS CO8, UI_DESIGN 15.5): the VICTORY banner for [param info] (RunSession.bout_victory), with the
## "Victory! The crowd pays 60 (+15 clean)." line in the log and a toast. DungeonScene writes the win once it held.
func show_victory(info: Dictionary) -> void:
	var text := ColosseumText.victory(int(info.get("prize", 0)), int(info.get("clean_bonus", 0)))
	if _ctx != null:
		_ctx.log_ui(text, &"success")
		_ctx.toast(text, &"success")
	_banner.place(_free_rect, map_area_rect())
	_banner.show_victory(text)
	_refresh_bout_strip()


## Addition (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6): a won bout's banner in stages
## for [param info] (RunSession.bout_victory): the same log line and toast as [method show_victory], then the banner
## opened by FloorBanner.open_victory with the purse (the prize less the clean bonus) and the bonus. Returns the
## banner, which BoutFanfare's timeline stamps, shines, counts and fades.
func open_victory(info: Dictionary) -> FloorBanner:
	var prize := int(info.get("prize", 0))
	var bonus := int(info.get("clean_bonus", 0))
	var text := ColosseumText.victory(prize, bonus)
	if _ctx != null:
		_ctx.log_ui(text, &"success")
		_ctx.toast(text, &"success")
	_banner.place(_free_rect, map_area_rect())
	_banner.open_victory(prize - bonus, bonus)
	_refresh_bout_strip()
	return _banner


# The bout strip from the run as it stands (after a replayed batch or a refresh).
func _refresh_bout_strip() -> void:
	if _bout_strip == null or _ctx == null or _ctx.run == null:
		return
	_bout_strip.refresh(_ctx.run)
	_place_bout_strip()


# The strip across the top of the map area: 4 px from its top, MapW - 16 wide, centred (UI_DESIGN 15.5).
func _place_bout_strip() -> void:
	if _bout_strip == null or _map_area == null:
		return
	_bout_strip.position = Vector2(8, 4)
	_bout_strip.size = Vector2(maxf(0.0, _map_area.size.x - 16.0), BoutStrip.HEIGHT)


## Proposed: The map area in canvas coordinates.
func map_area_rect() -> Rect2:
	if _map_area == null or not _map_area.is_inside_tree():
		return Rect2()
	return _map_area.get_global_rect()


## Proposed: The sidebar in canvas coordinates (tooltip frames, world tooltips' bounds).
func sidebar_rect() -> Rect2:
	if _sidebar == null or not _sidebar.is_inside_tree():
		return Rect2()
	return _sidebar.get_global_rect()


## Proposed: The hotbar (WorldInput activates its slots; Targeting reads them for quick cast).
func hotbar() -> Hotbar:
	return _sidebar.hotbar() if _sidebar != null else null


## Proposed: The In-view list (its order is the Tab order).
func in_view() -> InViewList:
	return _sidebar.in_view() if _sidebar != null else null


## Proposed: The feature chip (Travel and WorldInput show their status in it).
func feature_chip() -> FeatureChip:
	return _chip


## Proposed: The one-time tips (DungeonScene puts it in the context).
func tips() -> Tips:
	return _tips


## Proposed addition: The sidebar (tests, captures).
func sidebar() -> Sidebar:
	return _sidebar


## Proposed addition: The floor banner (tests, captures).
func floor_banner() -> FloorBanner:
	return _banner


## Proposed addition: The target card (tests, captures).
func target_card() -> TargetCard:
	return _target_card


## Proposed addition: The edge arrows (tests, captures).
func edge_arrows() -> EdgeArrows:
	return _edge_arrows


## Proposed addition: The world drop zone (tests).
func drop_zone() -> DropZone:
	return _drop_zone


## Proposed addition: What the sidebar shows now (the replayed picture): level, xp, xp_next, round (the round counter
## the screen shows), turn (the same counter, S6), floor (0-based) and log_round (the round a log line that is not
## replayed is written under: the shown round, or the newest line's when a replay has already written lines of the
## round it plays, so a refusal during a replay never reads as older than the lines above it).
func shown_state() -> Dictionary:
	var xp_next := 0
	if _ctx != null and _ctx.run != null and _ctx.run.game != null and _ctx.run.game.progression != null \
			and _ctx.run.game.progression.level_curve != null:
		xp_next = _ctx.run.game.progression.level_curve.xp_for_next(_shown_level)
	return {"level": _shown_level, "xp": _shown_xp, "xp_next": xp_next, "round": _shown_round,
			"turn": _shown_round, "floor": _shown_floor, "log_round": log_round()}


## Proposed addition: The round a log line that is not replayed (a free command's, a refusal, a tip) is written under:
## the shown round, or the newest line's round when the replay has already written lines of the round it plays.
func log_round() -> int:
	var round_index := _shown_round
	if _ctx != null and _ctx.messages != null:
		round_index = maxi(round_index, _ctx.messages.latest_round())
	return round_index


## Proposed: Shows the floor banner (DungeonScene at run start; the replay's floor_entered after a descent).
func show_floor_banner() -> void:
	if _ctx == null or _ctx.run == null:
		return
	_banner.place(_free_rect, map_area_rect())
	_banner.show_floor(_ctx.run)


## Addition (milestone 22 step 3, DECISIONS LV15; UI_DESIGN 34.4): the current floor's boss's banner (FloorBanner.
## show_boss: "BOSS", its name, "Lv 50 · its powers"), at the beat of its first sight's line.
func show_boss_banner() -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.current_floor == null or _ctx.run.current_floor.boss == null:
		return
	var room := _ctx.run.current_floor.boss
	_banner.place(_free_rect, map_area_rect())
	_banner.show_boss(room.boss_name(), room.level, room.power_names())


## Addition (DECISIONS JU9; ARCHITECTURE §39.3): the low-health heartbeat, which follows the hero's health as the HUD
## shows it (made on first use).
func heartbeat() -> HeartbeatLoop:
	if _heartbeat == null:
		_heartbeat = HeartbeatLoop.new()
		_heartbeat.name = "Heartbeat"
		add_child(_heartbeat)
	return _heartbeat


## Proposed: Reconciles every part to the run state.
func refresh() -> void:
	if _ctx == null or _ctx.run == null:
		return
	var run := _ctx.run
	_sync_shown_from_run()
	var vitals := _sidebar.vitals()
	var hero := run.player
	if hero != null and hero.stats != null:
		var hp := _ctx.replay.displayed_hp(hero.id) if _ctx.replay != null else \
				Vector2(hero.stats.hp.current, hero.stats.hp.maximum())
		vitals.set_health(hp.x, hp.y, true)
		heartbeat().set_health(hp.x, hp.y)
		vitals.set_mana(hero.stats.mana.current, hero.stats.mana.maximum(), true)
	_refresh_xp(true)
	_refresh_regen()
	vitals.set_threat(_incoming_threat())
	_sidebar.hotbar().set_round(_shown_round)
	_sidebar.refresh()
	_remember_skills(true)
	_refresh_badges()
	_update_feature()
	_edge_arrows.refresh(_free_rect)
	_tips.check_state(_sidebar.in_view().entity_ids().size())
	_refresh_bout_strip()
	_update_caption()


## Proposed: The MP bar's cost ghost (S9) for a skill, or the wand of [param stack_uid], hovered outside the hotbar (a
## Skills-tab row; the hotbar and targeting drive it themselves).
func preview_cost(skill: SkillDef, stack_uid: int = 0) -> void:
	if _ctx == null or _ctx.run == null or _ctx.run.player == null or _aiming:
		return
	var cost := 0
	if stack_uid != 0:
		var bag := _ctx.run.player.inventory
		var stack := bag.stack_at(bag.find_uid(stack_uid)) if bag != null else null
		cost = ItemUse.mana_cost_of(stack.def) if stack != null else 0
	elif skill != null:
		cost = skill.mana_cost
	_show_cost(float(cost))


## Proposed: The HP bar's heal preview (S8: "24 » 30" and the gain segment) for a hovered heal.
func preview_heal(amount: int) -> void:
	if _aiming:
		return
	_sidebar.vitals().set_heal_preview(float(maxi(amount, 0)))


## Proposed: Removes the cost and heal previews.
func clear_previews() -> void:
	if _sidebar != null:
		_sidebar.vitals().clear_previews()


# --- the replayed picture ------------------------------------------------------------------------------------------


func _on_event_played(ev: VisualEvent) -> void:
	if _ctx == null or _ctx.run == null:
		return
	var hero_id := _ctx.run.player.id if _ctx.run.player != null else -1
	match ev.kind:
		Enums.VisualKind.LOG:
			if ev.entity_id != 0 and _ctx.replay != null and not _ctx.replay.shows_alert_of(ev.entity_id):
				return
			_ctx.messages.add(ev.text, ev.tag, _event_round())
			# A bag result is a toast too (4.9, 4.21, G21): what a full bag left on the floor, after a step onto a pile
			# (G22's auto-pickup, the main pickup path) or a chest's overflow, at the beat of its line.
			if is_bag_full_line(ev.text):
				Overlay.toast(ev.text, &"warning")
			# Milestone 22 step 3 (DECISIONS LV15; UI_DESIGN 34.4): the boss's first sight shows its banner.
			if ev.boss:
				show_boss_banner()
		Enums.VisualKind.HP:
			if ev.entity_id == hero_id:
				_sidebar.vitals().set_health(ev.amount, ev.bar_maximum(), true)
				_tips.check_health(ev.amount, ev.bar_maximum())
				heartbeat().set_health(ev.amount, ev.bar_maximum())
			else:
				_sidebar.in_view().update_hp(ev.entity_id)
				_sidebar.party().update_hp(ev.entity_id, ev.amount, ev.bar_maximum())
		Enums.VisualKind.MANA:
			if ev.entity_id == hero_id:
				_sidebar.vitals().set_mana(ev.amount, ev.bar_maximum(), true)
			else:
				_sidebar.party().update_mana(ev.entity_id, ev.amount, ev.bar_maximum())
		Enums.VisualKind.CONDITIONS:
			if ev.entity_id == hero_id and _ctx.run.player.conditions != null:
				_sidebar.conditions().set_conditions(_ctx.run.player.conditions.instances())
		Enums.VisualKind.LEVEL_UP:
			# A guild member's level-up is its own (ARCHITECTURE §20.6): only the hero's moves the level line.
			if ev.entity_id == hero_id or ev.entity_id == 0:
				_on_level_up(ev.int_value)
		Enums.VisualKind.POPUP:
			if ev.tag == CombatText.POPUP_XP:
				_on_xp_gained()
		Enums.VisualKind.DEATH:
			_sidebar.in_view().drop(ev.entity_id)
			_sidebar.minimap().refresh()
		Enums.VisualKind.MOVE, Enums.VisualKind.TELEPORT, Enums.VisualKind.SPAWN, Enums.VisualKind.DESPAWN, \
				Enums.VisualKind.OPEN:
			_sidebar.minimap().refresh()
		Enums.VisualKind.PICKUP:
			# DECISIONS JU5 (ARCHITECTURE §39.3): the pickup's sound is the replay's (ReplayCues), at its beat.
			_sidebar.header().refresh()


func _on_batch_started(batch: VisualBatch) -> void:
	# DECISIONS JU11 (ARCHITECTURE §39.5): what still flies is shown at the latest when the next batch starts.
	_release_flights()
	_batch = batch
	_pending_level_ups = 0
	if batch == null:
		return
	var hero_id := _ctx.run.player.id if _ctx != null and _ctx.run != null and _ctx.run.player != null else -1
	for ev: VisualEvent in batch.flattened():
		if ev.kind == Enums.VisualKind.LEVEL_UP and (ev.entity_id == hero_id or ev.entity_id == 0):
			_pending_level_ups += 1
	_sidebar.minimap().refresh()


func _on_batch_finished() -> void:
	if _ctx == null or _ctx.run == null:
		return
	if _ctx.replay != null and _ctx.replay.pending_batches() > 0 and _batch != null:
		_shown_round = _batch.round_index + 1
	elif _ctx.run.turns != null:
		_shown_round = _ctx.run.turns.round_index
	_sidebar.header().set_turn(_shown_round)
	_sidebar.hotbar().set_round(_shown_round)
	_sidebar.hotbar().refresh()
	_refresh_regen()
	_refresh_bout_strip()
	if _ctx.replay != null and _ctx.replay.pending_batches() > 0:
		_refresh_threat_parts()


# The In-view list and the threat parts (the HP bar's threat stripe, the edge arrows and their threat chips) from the
# simulation. caught_up refreshes them with everything else, but it waits for the whole queue and its trailing feedback:
# during a chained walk (hold-to-walk, run, travel) a batch is always pending, so they follow each batch's end instead.
# The vitals keep the replayed HP and mana until caught_up.
func _refresh_threat_parts() -> void:
	_sidebar.in_view().refresh()
	_sidebar.vitals().set_threat(_incoming_threat())
	_edge_arrows.refresh(_free_rect)


# What the visible hostiles would deal if the hero waited (RunQueries.incoming_if_wait), 0 for a dead hero.
func _incoming_threat() -> float:
	var run := _ctx.run
	var hero := run.player
	if run.queries == null or hero == null or not hero.is_alive():
		return 0.0
	return float(run.queries.incoming_if_wait().get("total", 0.0))


func _on_floor_entered(floor_index: int) -> void:
	_shown_floor = floor_index
	_sidebar.header().refresh()
	_sidebar.minimap().refresh()
	show_floor_banner()


func _on_busy_changed(busy: bool) -> void:
	if busy and _ctx != null and _ctx.targeting != null and not _aiming:
		_ctx.targeting.clear_hover_preview()


func _on_round_resolved_without_replay(_batch_done: VisualBatch) -> void:
	refresh()


func _on_level_up(level: int) -> void:
	var run := _ctx.run
	_shown_level = level
	_pending_level_ups = maxi(_pending_level_ups - 1, 0)
	var curve: LevelCurve = run.game.progression.level_curve if run.game != null and run.game.progression != null \
			else null
	var at_max := curve != null and level >= curve.max_level
	var next_xp := 0
	var next_max := curve.xp_for_next(level) if curve != null else 1
	if _pending_level_ups == 0 and level == run.profile.level:
		next_xp = run.profile.xp
	_shown_xp = next_xp
	_sidebar.vitals().play_level_up(next_xp, next_max, at_max)
	_sidebar.header().set_level(level)
	_sidebar.header().flash_level()
	var points := run.profile.skill_points
	_sidebar.commands().set_points_badge(points)
	var key := UiFormat.action_text(&"toggle_character")
	var line := "Level %d!" % level
	if points > 0:
		line += " You have %s: press %s to spend it." % [UiFormat.count_noun(points, "attribute point"),
				key if not key.is_empty() else "C"]
		if points > 1:
			line = line.trim_suffix("it.") + "them."
	# DECISIONS JU6 (ARCHITECTURE §39.3): the level-up's sound is the replay's jingle_level_up, at its beat.
	Overlay.toast(line, &"success")


func _on_xp_gained() -> void:
	if _pending_level_ups > 0:
		return
	_refresh_xp(true)


# --- flights to the HUD (milestone 20 step 4; DECISIONS JU11; ARCHITECTURE §39.5; UI_DESIGN 32.6) -------------------


## Addition (DECISIONS JU11; ARCHITECTURE §39.5): the canvas point a flight of [param kind] lands on: the middle of
## the gold row's number (ReplayBursts.FLY_GOLD), the Bag button's centre (FLY_BAG) or the XP bar's centre (FLY_XP);
## DungeonView.NO_TARGET for another kind or while the sidebar is not shown. DungeonView reads it through
## set_fly_targets (Hud.bind).
func fly_target(kind: StringName) -> Vector2:
	if _sidebar == null or not _sidebar.is_inside_tree() or not _sidebar.is_visible_in_tree():
		return DungeonView.NO_TARGET
	match kind:
		ReplayBursts.FLY_GOLD:
			return _sidebar.header().gold_anchor()
		ReplayBursts.FLY_BAG:
			var bag := _sidebar.commands().button(CommandButtons.COMMAND_BAG)
			if bag != null:
				return bag.get_global_rect().get_center().floor()
		ReplayBursts.FLY_XP:
			return _sidebar.vitals().xp_bar().get_global_rect().get_center().floor()
	return DungeonView.NO_TARGET


## Addition: the flights still in the air (tests, tools: the HUD shows the run's values once it is 0).
func flights_pending() -> int:
	return _flights.size()


## Addition: the XP the bar holds back for orbs still in the air (tests).
func held_xp() -> int:
	return _held_xp


# A flight left: its gold or XP waits for it. XP is held only when the bar shows this level's progress without a
# level-up to come in the batch (the level-up beat fills the bar its own way).
func _on_flight_started(flight_id: int, kind: StringName, amount: int) -> void:
	var flight := {"kind": kind, "amount": amount, "held": false}
	match kind:
		ReplayBursts.FLY_GOLD:
			_sidebar.header().hold_gold(amount)
			flight["held"] = true
		ReplayBursts.FLY_XP:
			var run := _ctx.run if _ctx != null else null
			if run != null and run.profile != null and _pending_level_ups == 0 and _shown_level == run.profile.level \
					and run.profile.xp - _held_xp - amount >= 0:
				_held_xp += amount
				flight["held"] = true
	_flights[flight_id] = flight


# A flight landed: the gold row counts up, the XP bar fills (with a tick), the Bag button bumps.
func _on_flight_landed(flight_id: int, kind: StringName, _amount: int) -> void:
	if kind == ReplayBursts.FLY_BAG:
		_sidebar.commands().bump(CommandButtons.COMMAND_BAG)
	elif kind == ReplayBursts.FLY_XP:
		Audio.play_pitched(UiMotion.COUNT_TICK, 1.0 + UiMotion.COUNT_PITCH_RISE)
	if _flights.has(flight_id):
		_release_flight(flight_id)


# Shows what every flight still in the air carries (the next batch starts).
func _release_flights() -> void:
	for flight_id: int in _flights.keys():
		_release_flight(flight_id)


func _release_flight(flight_id: int) -> void:
	var flight: Dictionary = _flights[flight_id]
	_flights.erase(flight_id)
	if not bool(flight["held"]):
		return
	var amount := int(flight["amount"])
	match StringName(flight["kind"]):
		ReplayBursts.FLY_GOLD:
			_sidebar.header().land_gold(amount)
		ReplayBursts.FLY_XP:
			_held_xp = maxi(0, _held_xp - amount)
			if _pending_level_ups == 0 and _ctx != null and _ctx.run != null:
				_refresh_xp(true)


## Addition: Whether [param text] is the core's bag-full line ("Your bag is full: Long Sword stays on the floor.",
## ItemPiles.bag_full_line, logged after a pickup or a chest's opening left items on the floor), which the HUD toasts
## when it replays (UI_DESIGN 4.9, 4.21). The prefix is read from the core's own line, so a new wording follows it.
static func is_bag_full_line(text: String) -> bool:
	var none: Array[ItemStack] = []
	var prefix := ItemPiles.bag_full_line(none).get_slice(":", 0)
	return not prefix.is_empty() and text.begins_with(prefix + ":")


# The round counter a replayed line belongs to (MessageLog's "round"): the counter after the round it describes (a
# resolved batch of round r reads under "Turn r + 1", the number the sidebar shows once that round has played); the
# opening batch, which resolves no round, keeps the counter it starts at.
func _event_round() -> int:
	if _batch == null:
		return _shown_round
	return _batch.round_index + (0 if _batch.turn_actors.is_empty() else 1)


# --- free commands and the run's notify signals ----------------------------------------------------------------------


func _on_message_logged(line: String, tone: StringName) -> void:
	_ctx.messages.add(line, tone, log_round())


## Addition (UI_DESIGN 22.2): the SNEAK chip of the conditions row (null while the party walks), for tests.
func sneak_chip() -> UiChip:
	return _sidebar.conditions().sneak_chip() if _sidebar != null else null


# DECISIONS ST9 (UI_DESIGN 22.2): the toggle is free (no round, no replay), so the SNEAK chip follows it at once.
func _on_sneak_changed(_on: bool) -> void:
	if _sidebar == null or _ctx == null or _ctx.run == null or _ctx.run.player == null:
		return
	if _ctx.run.player.conditions != null:
		_sidebar.conditions().set_conditions(_ctx.run.player.conditions.instances())


func _on_profile_changed() -> void:
	if not _replay_idle():
		return
	_sync_shown_from_run()
	_sidebar.header().refresh()
	_refresh_xp(false)
	_refresh_badges()


func _on_bag_changed() -> void:
	if not _replay_idle():
		return
	_sidebar.header().refresh()
	_sidebar.hotbar().refresh()
	_refresh_badges()
	_update_feature()


# True when the screen shows the simulation's state: no round is resolving (a round's own notify signals fire before
# its batch is even queued) and the replay has nothing left to play. Free commands happen only then.
func _replay_idle() -> bool:
	if _ctx == null:
		return true
	if _ctx.run != null and _ctx.run.turns != null and _ctx.run.turns.phase == Enums.TurnPhase.RESOLVING:
		return false
	return _ctx.replay == null or (not _ctx.replay.is_busy() and _ctx.replay.pending_batches() == 0)


# --- targeting, look mode, the buffer, travel ------------------------------------------------------------------------


func _on_targeting_started(skill: SkillDef, stack_uid: int) -> void:
	_aiming = true
	_sidebar.hotbar().set_active(skill, stack_uid)
	_sidebar.set_aiming(true)
	_edge_arrows.set_aiming(true)
	_place_map_elements()
	if _ctx.targeting != null:
		_on_preview_changed(_ctx.targeting.preview())


func _on_preview_changed(preview: TargetPreview) -> void:
	if preview == null or preview.hover_only:
		return
	if not _aiming:
		return
	_sidebar.cast_panel().show_preview(preview)
	_sidebar.in_view().set_predictions(preview)
	_target_card.set_bounds(_free_rect)
	_target_card.show_preview(preview)
	var vitals := _sidebar.vitals()
	var hero := _ctx.run.player
	var mana := hero.stats.mana.current if hero != null and hero.stats != null else 0.0
	vitals.set_cost_preview(float(preview.mana_cost), mana >= float(preview.mana_cost))
	var own := InViewList.hit_of(preview, hero.id) if hero != null else {}
	vitals.set_heal_preview(float(own.get("heal", 0.0)))


# An invalid confirm flashes line 3 in danger with its reason (7.7); "no target" and "no valid targets" (Enter or Tab
# with nothing to aim at: 7.2, 7.6) flash the notice the preview already shows, in warning.
func _on_confirm_refused(reason: String) -> void:
	if not _aiming:
		return
	var notice := reason == TargetPreview.NO_TARGET_TEXT or reason == TargetPreview.NO_VALID_TARGETS_TEXT
	_sidebar.cast_panel().flash_outcome(not notice, "" if notice else reason)


func _on_targeting_ended(_confirmed: bool) -> void:
	_aiming = false
	_sidebar.hotbar().set_active(null, 0)
	_sidebar.set_aiming(false)
	_edge_arrows.set_aiming(false)
	_sidebar.in_view().set_predictions(null)
	_target_card.hide_card()
	_sidebar.vitals().clear_previews()
	_place_map_elements()
	_update_caption()


func _on_look_started() -> void:
	_looking = true
	_update_caption()


func _on_look_moved(_cell: Vector2i, entity_id: int) -> void:
	_sidebar.in_view().set_highlighted(entity_id)


func _on_look_ended() -> void:
	_looking = false
	_sidebar.in_view().set_highlighted(0)
	_update_caption()


func _on_buffer_changed(_action: Action, source: Control) -> void:
	_sidebar.hotbar().set_queued_source(source)


func _on_travel_status(status: String) -> void:
	if status.is_empty():
		_chip.clear_status()
	else:
		_chip.show_status(status)


# --- hotbar hover: caption, cost ghost, heal preview, Targeting's hover preview (7.11) ---------------------------------


func _on_slot_hovered(index: int, inside: bool) -> void:
	_hovered_slot = index if inside else -1
	_update_caption()
	if _aiming or _ctx == null or _ctx.run == null:
		return
	var vitals := _sidebar.vitals()
	vitals.clear_previews()
	if _ctx.targeting != null:
		_ctx.targeting.clear_hover_preview()
	if not inside:
		return
	var run := _ctx.run
	var model := _ctx.hotbar
	var skill := model.skill_at(index, run)
	var def := model.item_at(index, run)
	var hero := run.player
	if hero == null:
		return
	if skill != null and hero.skills != null and hero.skills.is_available(skill):
		_show_cost(float(skill.mana_cost))
		var heal := run.queries.predict_heal(skill, hero.id) if run.queries != null else 0
		if heal > 0:
			vitals.set_heal_preview(float(heal))
		if skill.needs_aim() and _replay_idle() and _ctx.targeting != null and run.queries != null \
				and run.queries.skill_ready(skill).is_empty():
			_ctx.targeting.show_hover_preview(skill)
	elif def != null and model.stack_uid_at(index, run) != 0:
		_show_cost(float(ItemUse.mana_cost_of(def)))
		var use_skill := ItemUse.use_skill_of(def)
		if use_skill != null and run.queries != null:
			var gain := run.queries.predict_heal(use_skill, hero.id)
			if gain > 0:
				vitals.set_heal_preview(float(gain))


func _show_cost(cost: float) -> void:
	var hero := _ctx.run.player
	if cost <= 0.0 or hero == null or hero.stats == null:
		_sidebar.vitals().set_cost_preview(0.0, true)
		return
	_sidebar.vitals().set_cost_preview(cost, hero.stats.mana.current >= cost)


func _update_caption() -> void:
	if _sidebar == null:
		return
	if _looking:
		_sidebar.set_caption_hint(look_caption(_sidebar.hint_width))
		return
	if _hovered_slot >= 0:
		var caption := _sidebar.hotbar().caption_for(_hovered_slot)
		_sidebar.set_caption(caption["text"], caption["dim"])
		return
	if _aiming and _ctx != null and _ctx.targeting != null:
		var index := _sidebar.hotbar().index_of_skill(_ctx.targeting.current_skill())
		if index >= 0:
			var aimed := _sidebar.hotbar().caption_for(index)
			_sidebar.set_caption(aimed["text"], aimed["dim"])
			return
	_sidebar.set_caption("1-9 cast%sdrag skills or items here" % UiFormat.SEPARATOR, true)


# --- the sidebar's gestures -----------------------------------------------------------------------------------------


func _on_row_clicked(entity_id: int) -> void:
	if _ctx == null or _ctx.look == null or _ctx.run == null:
		return
	var e := _ctx.run.registry.get_entity(entity_id) if _ctx.run.registry != null else null
	if e != null:
		_ctx.look.begin(e.cell, entity_id)


func _on_row_double_clicked(entity_id: int) -> void:
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.open_inspect(entity_id, false)


func _on_minimap_travel(cell: Vector2i) -> void:
	if _ctx != null and _ctx.travel != null:
		_ctx.travel.travel_to(cell, 0, false)


func _on_messages_requested() -> void:
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.toggle_messages(false)


func _on_command(command: StringName) -> void:
	if _ctx == null:
		return
	Audio.play(&"ui_select")
	match command:
		CommandButtons.COMMAND_BAG:
			if _ctx.windows != null:
				_ctx.windows.toggle_character(WindowManager.TAB_BAG, false)
		CommandButtons.COMMAND_STATS:
			if _ctx.windows != null:
				_ctx.windows.toggle_character(WindowManager.TAB_STATS, false)
		CommandButtons.COMMAND_SKILLS:
			if _ctx.windows != null:
				_ctx.windows.toggle_character(WindowManager.TAB_SKILLS, false)
		CommandButtons.COMMAND_MAP:
			if _ctx.windows != null:
				_ctx.windows.toggle_map()
		CommandButtons.COMMAND_MENU:
			if _ctx.dialogs != null:
				_ctx.dialogs.open_escape_menu()


func _on_feature_activated(action: StringName) -> void:
	if _ctx == null:
		return
	# During a stash session the chip shows the Stash tab, free (G20: opening a window costs nothing), without the
	# keyboard (a click, 6.1); a bump would cost a turn for nothing (4.12).
	if bool(_feature.get(FEATURE_STASH_OPEN, false)) and _ctx.run != null and _ctx.run.stash_open \
			and _ctx.windows != null:
		_ctx.windows.open_character(WindowManager.TAB_STASH, false)
		return
	if _ctx.world_input != null:
		_ctx.world_input.perform(action)


# --- the world drop zone (6.6) --------------------------------------------------------------------------------------


func _world_drop_filter(payload: SlotPayload) -> String:
	match payload.kind:
		SlotPayload.KIND_HOTBAR, SlotPayload.KIND_BAG:
			return ""
		SlotPayload.KIND_EQUIP:
			return "Take it off first."
		SlotPayload.KIND_STASH:
			return "Take it into your bag first."
	return "That doesn't go there."


func _on_world_dropped(payload: SlotPayload, _at: Vector2) -> void:
	if _ctx == null:
		return
	if payload.is_from(SlotPayload.KIND_HOTBAR):
		if _ctx.hotbar != null:
			_ctx.hotbar.clear_slot(payload.index)
	elif payload.is_from(SlotPayload.KIND_BAG):
		ItemCommands.drop(_ctx, payload.uid, payload.split, payload.source as Control)


func _on_world_drop_refused(_payload: SlotPayload, reason: String) -> void:
	if not reason.is_empty():
		Overlay.toast(reason, &"warning")
		Audio.play(&"ui_error")


# --- refresh helpers -------------------------------------------------------------------------------------------------


func _sync_shown_from_run() -> void:
	var run := _ctx.run
	_shown_round = run.turns.round_index if run.turns != null else 0
	_shown_level = run.profile.level if run.profile != null else 1
	_shown_xp = run.profile.xp if run.profile != null else 0
	_shown_floor = run.floor_index


func _refresh_xp(animate: bool) -> void:
	var run := _ctx.run
	if run.profile == null:
		return
	var at_max := run.experience != null and run.experience.is_max_level()
	var next := run.experience.xp_for_next() if run.experience != null else 1
	_shown_xp = run.profile.xp
	# DECISIONS JU11: the bar waits for the XP orbs still flying to it.
	_sidebar.vitals().set_xp(maxi(0, run.profile.xp - _held_xp), next, at_max, animate)


func _refresh_regen() -> void:
	var run := _ctx.run
	# DECISIONS AT11: one segment a turn of the next point at the hero's Mana Regen, lit by its store.
	var interval := HudTooltips.regen_interval(run)
	var hero := run.player
	var full := hero == null or hero.stats == null or hero.stats.mana.current >= hero.stats.mana.maximum()
	var since := HudTooltips.regen_since(run) if interval > 0 else 0
	_sidebar.vitals().set_regen(since, interval, interval > 0 and not full)


func _refresh_badges() -> void:
	var run := _ctx.run
	var commands := _sidebar.commands()
	commands.set_points_badge(run.profile.skill_points if run.profile != null else 0)
	var bag := run.player.inventory if run.player != null else null
	commands.set_bag_full(bag != null and bag.is_full())


# The skills the hero has had since the run started; a new one is auto-placed (3.5: "Heal added to slot 3.").
func _remember_skills(place: bool) -> void:
	var hero := _ctx.run.player
	if hero == null or hero.skills == null:
		return
	for skill: SkillDef in hero.skills.available():
		if not HotbarModel.is_bindable_skill(skill):
			continue
		var id := String(skill.id)
		if _known_skills.has(id):
			continue
		_known_skills[id] = true
		if not place or _ctx.hotbar.index_of(HotbarModel.KIND_SKILL, id) >= 0:
			continue
		var index := _ctx.hotbar.auto_place(id)
		Overlay.toast(HotbarModel.placed_text(CombatText.def_name(skill), index), &"info")
		if index >= 0:
			_sidebar.hotbar().sparkle(index)


# What the context key does where the hero stands (3.4 feature chip), computed at idle.
func _update_feature() -> void:
	_feature = feature_for(_ctx.run)
	_apply_feature()


# Shows the feature computed last; during a stash session nothing is offered while the Stash tab shows (the chip
# would offer what is already in front of the player), and "Show the stash" while it does not.
func _apply_feature() -> void:
	if _chip == null:
		return
	var stash_session := bool(_feature.get(FEATURE_STASH_OPEN, false))
	if _feature.is_empty() or (stash_session and (_stash_tab_showing() or _ctx == null or _ctx.run == null \
			or not _ctx.run.stash_open)):
		_chip.clear_feature()
	else:
		_chip.show_feature(_feature["text"], _feature["action"])


# Whether the Character window is open on the Stash tab.
func _stash_tab_showing() -> bool:
	if _ctx == null or _ctx.windows == null or not is_instance_valid(_ctx.windows):
		return false
	var window := _ctx.windows.character()
	return window != null and window.is_open() and window.current_tab() == WindowManager.TAB_STASH


## Proposed addition: The feature chip's content for the hero's cell (3.4): {text, action} or {}: the stairs ("Go down
## to floor 2", descend), the exit door ("Leave the dungeon", leave), a pile left by a full bag ("Pick up: Plate
## Armour (bag full)", pick_up), an adjacent chest or stash chest ("Open the chest", "Open the stash", interact).
## During a stash session the stash chest gives "Show the stash" with [constant FEATURE_STASH_OPEN] true: the HUD
## hides it while the Stash tab shows, and its click opens the tab for free.
static func feature_for(run: RunSession) -> Dictionary:
	if run == null or run.player == null or run.current_floor == null or not run.player.is_alive() or run.ended:
		return {}
	var hero := run.player
	var dfloor := run.current_floor
	var feature := dfloor.occupancy.feature_at(hero.cell)
	if feature != null and feature.interact == Enums.InteractKind.STAIRS_DOWN and run.can_descend():
		return {"text": "Go down to floor %d" % (run.floor_index + 2), "action": &"descend"}
	if feature != null and feature.interact == Enums.InteractKind.EXIT:
		return {"text": "Leave the dungeon", "action": &"leave"}
	for e: Entity in dfloor.occupancy.at(hero.cell):
		if e.is_pile():
			var first: ItemStack = e.pile[0]
			var label := UiFormat.with_count(CombatText.def_name(first.def), first.count) if first != null else "items"
			if e.pile.size() > 1:
				label += " +%d more" % (e.pile.size() - 1)
			var full := hero.inventory != null and first != null and first.def != null \
					and not first.def.is_currency and hero.inventory.room_for(first.def) <= 0
			return {"text": "Pick up: %s%s" % [label, " (bag full)" if full else ""], "action": &"pick_up"}
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if not dfloor.in_bounds(c) or not dfloor.corner_ok(hero.cell, c):
			continue
		for e: Entity in dfloor.occupancy.at(c):
			if not e.is_alive():
				continue
			if e.interact == Enums.InteractKind.CHEST:
				return {"text": "Open the chest", "action": &"interact"}
			if e.interact == Enums.InteractKind.STASH:
				if run.stash_open:
					return {"text": STASH_SHOW_TEXT, "action": &"interact", FEATURE_STASH_OPEN: true}
				return {"text": "Open the stash", "action": &"interact"}
	# UI_DESIGN 25.3: after a chest and the stash, an unused encounter's prop in reach ("Free the prisoner").
	for d: Vector2i in Dir8.ALL8:
		var c := hero.cell + d
		if not dfloor.in_bounds(c) or not dfloor.corner_ok(hero.cell, c):
			continue
		for e: Entity in dfloor.occupancy.at(c):
			if e.is_alive() and e.encounter != null and not e.encounter.is_used() and e.encounter.def != null:
				return {"text": e.encounter.def.act_label, "action": &"interact"}
	# UI_DESIGN 26.3: last, the unopened champion door the hero stands in front of.
	if Champions.near(run) != null:
		return {"text": RunDialogs.CHAMPION_ACT, "action": &"interact"}
	return {}


# --- placement in the free rect (2.3, 3.4) ---------------------------------------------------------------------------


func _place_map_elements() -> void:
	if _root == null or not is_inside_tree():
		return
	var canvas := _root.size
	var map_rect := map_area_rect()
	var area := _free_rect if _free_rect.has_area() else map_rect
	var chip_size := _chip.chip_size()
	_chip.visible = _chip.has_content() and not _aiming and area.size.x >= chip_size.x + 16.0
	_chip.size = chip_size
	_chip.position = Vector2(floorf(area.position.x + (area.size.x - chip_size.x) / 2.0),
			canvas.y - CHIP_BOTTOM - chip_size.y)
	Overlay.set_toast_region(toast_region_for(area, map_rect, canvas.y, _chip.visible, _docked_windows_bottom()))
	_banner.place(area, map_rect)
	_target_card.set_bounds(area)
	_place_bout_strip()
	var avoid: Array[Rect2] = []
	if _chip.visible:
		avoid.append(_chip.get_global_rect().grow(2.0))
	_edge_arrows.set_avoid(avoid)
	_edge_arrows.refresh(area)


## Addition: The toast region (Overlay.set_toast_region: centred in it, the bottom toast on its bottom edge) for the
## free rect [param area] in the map area [param map_rect] on a canvas [param height] px tall (3.4): the free rect
## when it is at least TOAST_MIN_FREE wide (narrow toasts wrap; a free rect never holds a docked window), else the
## map area. The bottom edge is H - 37 above a shown feature chip ([param chip_shown]), else H - 16; in the map-area
## fallback without the chip it is lowered, down to H - 4, so the stack starts under the lowest docked window
## ([param windows_bottom], 0 = none) with room for three one-line toasts when the canvas has it (at 800×450 with the
## Stash tab one toast fits under the window).
static func toast_region_for(area: Rect2, map_rect: Rect2, height: float, chip_shown: bool,
		windows_bottom: float = 0.0) -> Rect2:
	var bottom := height - (TOAST_BOTTOM_CHIP if chip_shown else TOAST_BOTTOM)
	if area.size.x >= TOAST_MIN_FREE or not map_rect.has_area():
		var free := area if area.has_area() else map_rect
		return Rect2(free.position.x, 0, free.size.x, bottom)
	if not chip_shown and windows_bottom > 0.0:
		bottom = clampf(windows_bottom + TOAST_ROOM, bottom, height - TOAST_BOTTOM_LOW)
	return Rect2(map_rect.position.x, 0, map_rect.size.x, bottom)


# The lowest bottom edge of the open docked windows in canvas coordinates (a window hidden for targeting counts: it
# comes back where it was), 0 without one. Undocked windows sit where the player dragged them and are not avoided.
func _docked_windows_bottom() -> float:
	if _ctx == null or _ctx.windows == null or not is_instance_valid(_ctx.windows):
		return 0.0
	var lowest := 0.0
	var windows: Array[DungeonWindow] = [_ctx.windows.character(), _ctx.windows.inspect(), _ctx.windows.messages()]
	for window: DungeonWindow in windows:
		if window != null and window.is_open() and not window.undocked:
			lowest = maxf(lowest, window.global_position.y + window.window_size.y)
	return lowest


func _on_canvas_resized() -> void:
	if _free_is_map:
		_free_rect = map_area_rect()
	_sidebar.layout_rows()
	_sidebar.in_view().refresh()
	_place_map_elements()


# The free rect's world area on the minimap (4.15: a 1-px border_hi rectangle), in cells.
func _update_view_rect() -> void:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or not _ctx.world.is_inside_tree():
		return
	var to_world := _ctx.world.get_global_transform_with_canvas().affine_inverse()
	var top_left := to_world * _free_rect.position
	var bottom_right := to_world * _free_rect.end
	var cells := Rect2(top_left / DungeonView.CELL_SIZE, (bottom_right - top_left) / DungeonView.CELL_SIZE)
	if not cells.is_equal_approx(_view_cells):
		_view_cells = cells
		_sidebar.minimap().set_view_rect(cells)


## Proposed addition: The look-mode caption (7.12) from the live keys that fits [param max_width] px as measured by
## [param measure] ([code]func(text: String) -> float[/code], the caption's font, upper case): LOOK_CAPTION if it
## fits, else LOOK_CAPTION_SHORT, else LOOK_CAPTION_KEYS, so the key that leaves look mode always shows.
static func look_caption(measure: Callable, max_width: float = Sidebar.CAPTION_WIDTH) -> String:
	var tab := _key(&"cycle_target", "Tab")
	var inspect := _key(&"inspect", "V")
	var go := _key(&"confirm", "Enter")
	var s := UiFormat.SEPARATOR
	var candidates := PackedStringArray([LOOK_CAPTION % [s, tab, s, inspect, s, go, s],
			LOOK_CAPTION_SHORT % [s, tab, s, inspect, s, go, s], LOOK_CAPTION_KEYS % [tab, s, inspect, s, go, s]])
	for text: String in candidates:
		if float(measure.call(text.to_upper())) <= max_width:
			return text
	return candidates[candidates.size() - 1]


func _on_setting_changed(key: StringName) -> void:
	# A rebind (UI_DESIGN 6.10; the in-run settings can rebind mid-run): the caption and the cast panel's key line read
	# the live keys. The hotbar, the command buttons, the feature chip and the In-view list follow it themselves.
	if not String(key).begins_with(Settings.CONTROLS_SECTION) or _sidebar == null:
		return
	_update_caption()
	if _aiming:
		_sidebar.cast_panel().refresh_keys()


static func _key(action: StringName, fallback: String) -> String:
	var text := UiFormat.action_text(action)
	return text if not text.is_empty() else fallback


static func _link(sig: Signal, handler: Callable) -> void:
	if not sig.is_null() and not sig.is_connected(handler):
		sig.connect(handler)


# A party frame's click: the Character window on that member (UI_DESIGN 13.9).
func _on_member_character(member_id: int) -> void:
	if _ctx != null and _ctx.windows != null:
		_ctx.windows.open_member(member_id)


# A party frame's right click or chip: the orders menu on that member (UI_DESIGN 13.9, 13.11).
func _on_member_orders(member_id: int) -> void:
	if _ctx != null and _ctx.world_input != null:
		_ctx.world_input.open_orders(member_id)
