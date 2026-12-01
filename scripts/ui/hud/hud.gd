class_name Hud
extends CanvasLayer
## The in-run HUD on CanvasLayer 10 (GDD §15.1-15.3; DD UI_DESIGN 2.3, 2.4, 3): the 240-px sidebar (H1-H17) and the
## map-area HUD placed from the free rect: the objective tracker (top-left), the boss bar (top-centre), the banners,
## the feature chip, the edge arrows, the target card, the corruption's ripple and vignette, and the world drop zone.
## It shows the replayed picture, not the simulation: values change on ReplayPlayer.event_played and are reconciled to
## the run once the replay has caught up; free commands refresh it at once. Root of scenes/ui/hud/hud.tscn, instanced
## by world.tscn as Hud. Every control is FOCUS_NONE.
##
## The replayed picture (DD's contract 6): the hero's HP and pool follow the replayed HP and MANA events, the
## conditions row the CONDITIONS events, the log the LOG events (alert lines of creatures the replay does not show are
## dropped; a bag-full line is toasted as well), the XP bar and the level line the "+N XP" popups and LEVEL_UP beats;
## the turn counter, the corruption bar and the hotbar cooldowns move on when a round's replay ends; everything is
## reconciled to the simulation when the replay has caught up. Free commands (RunSession.message_logged, the hunt's
## WorldSession.announced, profile_changed at idle, bag changes at idle) show at once. Without a replay (tests, tools)
## the HUD refreshes on every round_resolved.
##
## BE phase C3: the hunt's ANNOUNCE events (the stage, the warnings, a region, Lair Intel, quests, the boss's moments)
## become banners, toasts and motion through HuntMoments; a level-up shows GDD §16.7's toast and each new ability's
## toast "You learned Charge! — slot 2" with its icon flying from the hero to its hotbar slot (HudFlights, layer 11);
## the hunt's colour is set at bind (UiPalette.set_hunt). Flights to the HUD (DD milestone 20 step 4): the gold row
## and the XP bar wait for the replay's coins and XP orbs ([method fly_target]).

## The sidebar's width (GDD §15.2).
const SIDEBAR_WIDTH := 240
## The feature chip's distance from the canvas bottom.
const CHIP_BOTTOM := 8
## The bottom toast's distance from the canvas bottom with the feature chip showing (H - 37).
const TOAST_BOTTOM_CHIP := 37
## The bottom toast's distance from the canvas bottom without the chip (H - 16).
const TOAST_BOTTOM := 16
## Below this free-rect width toasts centre in the map area: a toast is at least ToastStack.MIN_WIDTH (120) wide with
## 8 px on each side.
const TOAST_MIN_FREE := 136
## In the map-area fallback, the bottom toast's lowest edge (H - 4), used to clear the docked windows.
const TOAST_BOTTOM_LOW := 4
## The room the map-area fallback keeps under the lowest docked window when the canvas allows it: a 4-px gap and three
## one-line toasts (21 px each) with their two 4-px gaps.
const TOAST_ROOM := 75
## The look-mode caption, built from the live keys.
const LOOK_CAPTION := "Look%s%s next%s%s details%s%s go%sEsc done"
## The look-mode caption that fits the 224-px caption row with the default keys.
const LOOK_CAPTION_SHORT := "Look%s%s next%s%s info%s%s go%sEsc"
## The shortest look-mode caption (long rebound keys): LOOK_CAPTION_SHORT without "LOOK · ".
const LOOK_CAPTION_KEYS := "%s next%s%s info%s%s go%sEsc"
## BE phase C3 (GDD §16.7): the level-up toasts, auto-assign on and off.
const LEVEL_UP_AUTO := "Level %d!%s"
const LEVEL_UP_POINTS := "Level %d! %s to spend (%s)"
## BE phase D4 (GDD §16.7): the chip of several levels gained at once.
const LEVEL_UP_TIMES := " ×%d"
## Gate D (GDD §16.7, D2's request): ability_learned sounds this long after the level-up jingle.
const LEARNED_CUE_DELAY := 0.3

var _ctx: WorldContext = null
var _free_rect: Rect2 = Rect2()
var _free_is_map: bool = true
var _shown_round: int = 0
var _shown_level: int = 1
var _shown_xp: int = 0
var _shown_floor: int = 0
var _batch: VisualBatch = null
var _pending_level_ups: int = 0
# BE phase D4: the levels gained so far in the batch (one toast with "×2" for several, GDD §16.7).
var _level_streak: int = 0
var _aiming: bool = false
var _looking: bool = false
var _hovered_slot: int = -1
var _known_skills: Dictionary[String, bool] = {}
var _view_cells: Rect2 = Rect2()
var _feature: Dictionary = {}
var _hunt: bool = false

@onready var _root: Control = %Root
@onready var _map_area: Control = %MapArea
@onready var _drop_zone: DropZone = %WorldDropZone
@onready var _edge_arrows: EdgeArrows = %EdgeArrows
@onready var _target_card: TargetCard = %TargetCard
@onready var _banner: FloorBanner = %FloorBanner
@onready var _chip: FeatureChip = %FeatureChip
@onready var _sidebar: Sidebar = %Sidebar
@onready var _tips: Tips = %Tips
@onready var _objectives: ObjectiveTracker = %ObjectiveTracker
@onready var _boss_bar: BossBar = %BossBar
@onready var _corruption_fx: CorruptionFx = %CorruptionFx
# The low-health heartbeat, made on first use.
var _heartbeat: HeartbeatLoop = null
# The flights to the HUD still in the air, by flight id ({"kind", "amount", "held"}), and the XP they hold back.
var _flights: Dictionary[int, Dictionary] = {}
var _held_xp: int = 0
# BE phase C3: the HUD's own flights (layer 11) and the hunt's moments.
var _hud_flights: HudFlights = null
var _moments: HuntMoments = null
# BE phase D4: the threat answers of a refresh pass, and what the hotbar was last refreshed for (_round_stamp).
var _threats: HudThreats = HudThreats.new()
var _hotbar_stamp: Array = []
# BE phase D4: the travel flag's pennant and edge arrow.
var _flag_marker: TravelFlagMarker = null


func _ready() -> void:
	_drop_zone.drop_filter = _world_drop_filter
	_drop_zone.dropped.connect(_on_world_dropped)
	_drop_zone.drop_refused.connect(_on_world_drop_refused)
	_chip.activated.connect(_on_feature_activated)
	_chip.content_changed.connect(_place_map_elements)
	get_viewport().size_changed.connect(_on_canvas_resized)
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_hud_flights = HudFlights.new()
	_hud_flights.name = "HudFlights"
	add_child(_hud_flights)
	_moments = HuntMoments.new(self)
	# BE phase D4 (GDD §4.5): the travel flag's pennant and arrow, under the map area's other elements.
	_flag_marker = TravelFlagMarker.new()
	_flag_marker.name = "TravelFlag"
	_map_area.add_child(_flag_marker)
	_map_area.move_child(_flag_marker, mini(1, _map_area.get_child_count() - 1))
	_flag_marker.resume_requested.connect(_on_flag_resume)
	_free_rect = map_area_rect()


func _exit_tree() -> void:
	if Overlay != null:
		Overlay.set_toast_region(Rect2())
		Overlay.set_modal_region(Rect2())


func _process(_delta: float) -> void:
	_update_view_rect()
	# GDD §15.3: banners wait under exclusive windows (the World Map, the POI dialogs) and modals.
	_banner.set_blocked(Overlay.has_modal() or _exclusive_open())


## Binds every part and connects to what the HUD follows: ReplayPlayer (event_played, batch_finished, busy_changed),
## the run (message_logged, profile_changed; a hunt's announced), Targeting, LookMode, PlayerInput (buffer_changed)
## and Travel (status_changed). WorldScene calls it after the run's start.
func bind(ctx: WorldContext) -> void:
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
	ctx.hotbar.bind_profile(ctx.run.profile)
	var session := HuntStatus.session_of(ctx.run)
	_hunt = session != null
	if session != null:
		# GDD §15.1: every boss fill, chip, stripe and marker reads the hunt's colour.
		UiPalette.set_hunt(session.boss_def.color)
		_link(session.announced, _on_announced)
	_sync_shown_from_run()
	var run := ctx.run
	_link(run.message_logged, _on_message_logged)
	_link(run.profile_changed, _on_profile_changed)
	if run.player != null and run.player.inventory != null:
		_link(run.player.inventory.changed, _on_bag_changed)
	if ctx.replay != null:
		_link(ctx.replay.event_played, _on_event_played)
		_link(ctx.replay.batch_started, _on_batch_started)
		_link(ctx.replay.batch_finished, _on_batch_finished)
		_link(ctx.replay.caught_up, _on_caught_up)
		_link(ctx.replay.floor_entered, _on_floor_entered)
		_link(ctx.replay.busy_changed, _on_busy_changed)
		_link(ctx.replay.flight_started, _on_flight_started)
		_link(ctx.replay.flight_landed, _on_flight_landed)
	else:
		_link(run.round_resolved, _on_round_resolved_without_replay)
	# The low-health vignette breathes with the heartbeat.
	if ctx.world != null and is_instance_valid(ctx.world) and ctx.world.screen_fx() != null:
		var screen := ctx.world.screen_fx()
		_link(heartbeat().rate_changed, screen.set_low_health)
		_link(heartbeat().beat_played, screen.breathe)
	# The world's flights land on the HUD's targets.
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
		_link(ctx.travel.flag_changed, _on_flag_changed)
	_flag_marker.bind(ctx)
	_sidebar.bind(ctx)
	_edge_arrows.bind(ctx)
	_target_card.bind(ctx)
	_objectives.bind(ctx)
	_boss_bar.bind(ctx)
	_moments.bind(ctx)
	_corruption_fx.set_vignette(session != null and session.clock != null and session.clock.warning_level >= 2)
	_link(_sidebar.hotbar().slot_hovered, _on_slot_hovered)
	_link(_sidebar.in_view().row_clicked, _on_row_clicked)
	_link(_sidebar.in_view().row_double_clicked, _on_row_double_clicked)
	_link(_sidebar.minimap().travel_requested, _on_minimap_travel)
	_link(_sidebar.minimap().map_requested, _on_command.bind(CommandButtons.COMMAND_MAP))
	_link(_sidebar.log_view().messages_requested, _on_messages_requested)
	_link(_sidebar.commands().command_pressed, _on_command)
	_link(_sidebar.boss_tracker().map_requested, _on_command.bind(CommandButtons.COMMAND_MAP))
	_link(_sidebar.boss_tracker().quests_requested, _on_command.bind(CommandButtons.COMMAND_QUESTS))
	_link(_sidebar.boss_tracker().details_requested, _on_boss_details)
	_link(_objectives.quests_requested, _on_command.bind(CommandButtons.COMMAND_QUESTS))
	_link(_objectives.map_requested, _on_objective_map)
	_link(_objectives.quest_requested, _on_objective_quest)
	_remember_skills(false)
	_tips.bind(ctx)
	if _free_is_map:
		_free_rect = map_area_rect()
	set_free_rect(_free_rect)
	refresh()
	_update_caption()


## Places the banners, the feature chip, the toasts (Overlay.set_toast_region), the objective tracker, the boss bar and
## the edge arrows in [param rect] (canvas coordinates) and keeps the Overlay's modal region on the map area.
func set_free_rect(rect: Rect2) -> void:
	_free_rect = rect if rect.has_area() else map_area_rect()
	_free_is_map = _free_rect.is_equal_approx(map_area_rect())
	Overlay.set_modal_region(map_area_rect())
	_place_map_elements()


## The free rect in use (canvas coordinates).
func free_rect() -> Rect2:
	return _free_rect


## The full-height Control left of the sidebar (offset_right -240) that map-area elements anchor to.
func map_area() -> Control:
	return _map_area


## The map area in canvas coordinates.
func map_area_rect() -> Rect2:
	if _map_area == null or not _map_area.is_inside_tree():
		return Rect2()
	return _map_area.get_global_rect()


## The sidebar in canvas coordinates (tooltip frames, world tooltips' bounds).
func sidebar_rect() -> Rect2:
	if _sidebar == null or not _sidebar.is_inside_tree():
		return Rect2()
	return _sidebar.get_global_rect()


## The hotbar (WorldInput activates its slots; Targeting reads them for quick cast).
func hotbar() -> Hotbar:
	return _sidebar.hotbar() if _sidebar != null else null


## The In-view list (its order is the Tab order).
func in_view() -> InViewList:
	return _sidebar.in_view() if _sidebar != null else null


## The feature chip (Travel and WorldInput show their status in it).
func feature_chip() -> FeatureChip:
	return _chip


## The one-time tips (WorldScene puts it in the context).
func tips() -> Tips:
	return _tips


## The sidebar (tests, captures).
func sidebar() -> Sidebar:
	return _sidebar


## The banners (DD's name: tests, captures, tools).
func floor_banner() -> FloorBanner:
	return _banner


## The target card (tests, captures).
func target_card() -> TargetCard:
	return _target_card


## The edge arrows (tests, captures).
func edge_arrows() -> EdgeArrows:
	return _edge_arrows


## The world drop zone (tests).
func drop_zone() -> DropZone:
	return _drop_zone


## BE phase C3: the objective tracker (tests, captures).
func objective_tracker() -> ObjectiveTracker:
	return _objectives


## BE phase C3: the boss bar (tests, captures).
func boss_bar() -> BossBar:
	return _boss_bar


## BE phase C3: the corruption's ripple and vignette (tests, captures).
func corruption_fx() -> CorruptionFx:
	return _corruption_fx


## BE phase C3: the HUD's own flights (tests).
func hud_flights() -> HudFlights:
	return _hud_flights


## BE phase C3: the boss tracker (WorldInput's V over it).
func boss_tracker() -> BossTracker:
	return _sidebar.boss_tracker() if _sidebar != null else null


## What the sidebar shows now (the replayed picture): level, xp, xp_next, round (the round counter the screen shows),
## turn (the same counter), floor (0-based) and log_round (the round a log line that is not replayed is written under).
func shown_state() -> Dictionary:
	var xp_next := 0
	if _ctx != null and _ctx.run != null:
		if _ctx.run.experience != null:
			xp_next = _ctx.run.experience.xp_for_next()
		elif _ctx.run.game != null and _ctx.run.game.progression != null \
				and _ctx.run.game.progression.level_curve != null:
			xp_next = _ctx.run.game.progression.level_curve.xp_for_next(_shown_level)
	return {"level": _shown_level, "xp": _shown_xp, "xp_next": xp_next, "round": _shown_round,
			"turn": _shown_round, "floor": _shown_floor, "log_round": log_round()}


## The round a log line that is not replayed (a free command's, a refusal, a tip) is written under: the shown round, or
## the newest line's round when the replay has already written lines of the round it plays.
func log_round() -> int:
	var round_index := _shown_round
	if _ctx != null and _ctx.messages != null:
		round_index = maxi(round_index, _ctx.messages.latest_round())
	return round_index


## The arena run's banner (DD's floor banner; a hunt shows THE HUNT BEGINS from its opening batch instead).
func show_floor_banner() -> void:
	if _ctx == null or _ctx.run == null or _hunt:
		return
	_banner.place(_free_rect, map_area_rect())
	_banner.show_floor(_ctx.run)


## The boss's first-sight banner from the hunt (the replay shows it from the boss_seen ANNOUNCE; kept for the tools).
func show_boss_banner() -> void:
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null else null
	if session == null or session.boss_def == null:
		return
	_banner.place(_free_rect, map_area_rect())
	_banner.show_banner(FloorBanner.KIND_BOSS, {"kicker": FloorBanner.BOSS_TEXT, "title": session.boss_def.full_name(),
			"sub": "Lv %d" % session.boss_def.level_for(session.mode), "hunt": true})


## GDD §2 S5, §16.12 "Run start": the HUD's arrival. The sidebar slides in from the right (S13), then the map-area
## HUD springs in: the tracker rows from the left 0.05 s apart and the minimap with the tooltip's pop (S11).
func play_arrival() -> void:
	_sidebar.play_intro()
	_objectives.play_intro()
	_sidebar.minimap().pop()


## The low-health heartbeat, which follows the hero's health as the HUD shows it (made on first use).
func heartbeat() -> HeartbeatLoop:
	if _heartbeat == null:
		_heartbeat = HeartbeatLoop.new()
		_heartbeat.name = "Heartbeat"
		add_child(_heartbeat)
	return _heartbeat


## Reconciles every part to the run state.
func refresh() -> void:
	_reconcile(true)


## BE phase D4: the threat answers of the refresh in progress (HudThreats), shared by the HP bar's threat stripe, the
## In-view rows and the edge arrows; outside a refresh it asks the core.
func threats() -> HudThreats:
	return _threats


## BE phase D4 (GDD §18.8): the per-round refresh when the replay has caught up. The same reconciliation as
## [method refresh], each part asked once: the threats come from one snapshot (HudThreats), the edge arrows ask only
## for the creatures they point at, the In-view rows and the feature chip redo nothing that did not change, and the
## hotbar is left as the round's last batch end refreshed it in this frame (nothing can change the run between that
## batch end and this signal but a free command, whose own handler refreshes the hotbar).
func _on_caught_up() -> void:
	_reconcile(false)


# The reconciliation: everything (a free command, the tests, a bind) when [param full], else the round's (the hotbar
# kept when the last batch end refreshed it this frame at this round).
func _reconcile(full: bool) -> void:
	if _ctx == null or _ctx.run == null:
		return
	var run := _ctx.run
	_threats.begin(run)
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
	var bar := _sidebar.hotbar()
	bar.set_round(_shown_round)
	var keep_hotbar := not full and _hotbar_stamp == _round_stamp()
	if not keep_hotbar:
		_hotbar_stamp = _round_stamp()
	# The Hunt band once, in refresh_hunt below (before D4 the tracker and the clock were refreshed twice).
	_sidebar.refresh(not keep_hotbar, not _hunt)
	_remember_skills(true)
	_update_feature()
	if _hunt:
		# refresh_hunt(false), with the tracker's change animated as the sidebar's refresh animated it before D4.
		_sidebar.boss_tracker().refresh(true)
		_objectives.refresh(false)
		_boss_bar.refresh()
		_sidebar.refresh_clock(_shown_round)
	_refresh_badges()
	_place_map_elements()
	_edge_arrows.refresh(_free_rect)
	_tips.check_state(_sidebar.in_view().entity_ids().size())
	_update_caption()
	_threats.end()


# BE phase D4: what makes the hotbar's picture current: the frame, the shown round and the hero's pool (a free command
# between a batch end and caught_up refreshes the hotbar itself).
func _round_stamp() -> Array:
	var hero := _ctx.run.player if _ctx != null and _ctx.run != null else null
	var mana := hero.stats.mana.current if hero != null and hero.stats != null else 0.0
	return [Engine.get_process_frames(), _shown_round, mana]


## BE phase C3: the hunt's parts from the session: the boss tracker (with [param animate], a gate change pops its chip,
## an Intel or counter change hops it and pings its well), the objective tracker, the boss bar and the corruption bar.
func refresh_hunt(animate: bool) -> void:
	if not _hunt or _ctx == null or _ctx.run == null:
		return
	_sidebar.boss_tracker().refresh(animate)
	_objectives.refresh(animate)
	_boss_bar.refresh()
	_sidebar.refresh_clock(_shown_round)
	_refresh_badges()
	_place_map_elements()


## The corruption bar's cost ghost (GDD §15.2 H1): the [param turns] a previewed travel path, map target or rest
## would spend; 0 hides it.
func set_turn_ghost(turns: int) -> void:
	if _sidebar != null:
		_sidebar.corruption().set_ghost(turns)


## The pool bar's cost ghost for a skill, or the wand of [param stack_uid], hovered outside the hotbar (a Skills-tab
## row; the hotbar and targeting drive it themselves).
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


## The HP bar's heal preview ("24 » 30" and the gain segment) for a hovered heal.
func preview_heal(amount: int) -> void:
	if _aiming:
		return
	_sidebar.vitals().set_heal_preview(float(maxi(amount, 0)))


## Removes the cost and heal previews.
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
			# A bag result is a toast too: what a full bag left on the floor, at the beat of its line.
			if is_bag_full_line(ev.text):
				Overlay.toast(ev.text, &"warning")
		Enums.VisualKind.ANNOUNCE:
			_moments.play(ev)
		Enums.VisualKind.HP:
			if ev.entity_id == hero_id:
				_sidebar.vitals().set_health(ev.amount, ev.bar_maximum(), true)
				_tips.check_health(ev.amount, ev.bar_maximum())
				heartbeat().set_health(ev.amount, ev.bar_maximum())
			else:
				_sidebar.in_view().update_hp(ev.entity_id)
				if ev.entity_id == _boss_bar.boss_id() and _boss_bar.is_showing():
					_boss_bar.set_health(ev.amount, ev.bar_maximum(), true)
		Enums.VisualKind.MANA:
			if ev.entity_id == hero_id:
				_sidebar.vitals().set_mana(ev.amount, ev.bar_maximum(), true)
		Enums.VisualKind.CONDITIONS:
			if ev.entity_id == hero_id and _ctx.run.player.conditions != null:
				_sidebar.conditions().set_conditions(_ctx.run.player.conditions.instances())
		Enums.VisualKind.LEVEL_UP:
			# Only the hero's level-up moves the level line.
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
			# The pickup's sound is the replay's (ReplayCues), at its beat.
			_sidebar.header().refresh()


# A free command's ANNOUNCE (a rumor's Lair Intel toast): shown at once.
func _on_announced(ev: VisualEvent) -> void:
	_moments.play(ev)


func _on_batch_started(batch: VisualBatch) -> void:
	# What still flies is shown at the latest when the next batch starts.
	_release_flights()
	_batch = batch
	_pending_level_ups = 0
	_level_streak = 0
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
	_sidebar.refresh_clock(_shown_round)
	_sidebar.hotbar().set_round(_shown_round)
	_sidebar.hotbar().refresh()
	_hotbar_stamp = _round_stamp()
	_refresh_regen()
	if _ctx.replay != null and _ctx.replay.pending_batches() > 0:
		_refresh_threat_parts()


# The In-view list and the threat parts (the HP bar's threat stripe, the edge arrows and their threat chips) from the
# simulation, at each batch's end while more batches wait (a chained walk never catches up until it stops).
func _refresh_threat_parts() -> void:
	_threats.begin(_ctx.run)
	_sidebar.in_view().refresh()
	_sidebar.vitals().set_threat(_incoming_threat())
	_edge_arrows.refresh(_free_rect)
	_threats.end()


# What the visible threats would deal if the hero waited (RunQueries.incoming_if_wait, through the refresh's threat
# snapshot), 0 for a dead hero.
func _incoming_threat() -> float:
	var run := _ctx.run
	if run.queries == null:
		return 0.0
	return _threats.incoming_total(run)


# BE phase C3: the replay's floor_entered is never emitted on the island (C2); an arena run keeps DD's banner.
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


# GDD §16.7 "HUD" and "Text": the XP bar fills and flashes, the level row flashes and hops, the toast (auto-assign on:
# "Level 8! (Dexterity +1, Strength +1)"; off: "Level 8! 2 attribute points to spend (C)", STATS "+2"); then each
# ability learned at that level: its toast and its icon's flight to its hotbar slot (a passive's to the SKILL button).
func _on_level_up(level: int) -> void:
	var run := _ctx.run
	var before := _shown_level
	_shown_level = level
	_pending_level_ups = maxi(_pending_level_ups - 1, 0)
	var at_max := run.experience != null and run.experience.is_max_level() and level == HeroProgress.level(run)
	var next_xp := 0
	var next_max := run.experience.xp_for_next() if run.experience != null and level == HeroProgress.level(run) else 1
	if _pending_level_ups == 0 and level == HeroProgress.level(run):
		next_xp = HeroProgress.xp(run)
	_shown_xp = next_xp
	_sidebar.vitals().play_level_up(next_xp, next_max, at_max)
	_sidebar.header().set_level(level)
	_sidebar.header().flash_level()
	var points := HeroProgress.points(run)
	_sidebar.commands().set_points_badge(points)
	# BE phase D4 (GDD §16.7 "Several at once"): one toast for the batch's last level, with its "×2" chip.
	_level_streak += 1
	if _pending_level_ups == 0:
		HuntToasts.timed(level_up_text(level, points, _spent_text(level), _level_streak), &"success", 2.5)
		_level_streak = 0
	if _hunt:
		_announce_abilities(before, level)


## BE phase C3 (GDD §16.7): the level-up toast: "Level 8! (Dexterity +1, Strength +1)" with Auto-assign on
## ([param spent] the points' part, "" for none), "Level 8! 2 attribute points to spend (C)" while [param points] wait.
## BE phase D4 (GDD §16.7 "Several at once"): [param levels] gained in one batch adds the "×2" chip after the level
## ("Level 9! ×2 (…)").
static func level_up_text(level: int, points: int, spent: String, levels: int = 1) -> String:
	var head := "Level %d!" % level + ((LEVEL_UP_TIMES % levels) if levels > 1 else "")
	if points > 0:
		var key := UiFormat.action_text(&"toggle_character")
		return "%s %s to spend (%s)" % [head, UiFormat.count_noun(points, "attribute point"),
				key if not key.is_empty() else "C"]
	return head + ((" " + spent) if not spent.is_empty() else "")


# The points part of the level's log line ("(Dexterity +1, Strength +1)"), read from the batch's own line (LevelUp.line).
func _spent_text(level: int) -> String:
	if _batch == null:
		return ""
	var head := "You reach level %d." % level
	for ev: VisualEvent in _batch.flattened():
		if ev.kind == Enums.VisualKind.LOG and ev.text.begins_with(head):
			var rest := ev.text.substr(head.length()).strip_edges()
			if rest.begins_with("("):
				return rest.substr(0, rest.find(")") + 1)
	return ""


# The abilities learned between [param from_level] and [param to_level]: their toasts and flights, 0.4 s apart.
func _announce_abilities(from_level: int, to_level: int) -> void:
	var session := HuntStatus.session_of(_ctx.run)
	if session == null or session.character == null or session.hero_state == null:
		return
	for unlock: AbilityUnlock in AbilityBook.unlocked_between(session.character, from_level, to_level):
		if unlock == null:
			continue
		var skill := unlock.skill
		var slot := session.hero_state.slot_of(HeroState.KIND_SKILL, skill.id) if skill != null else -1
		# LevelUp.toast: "You learned Charge! — slot 2" for an active, "You learned Second Wind!" for a passive.
		HuntToasts.timed(LevelUp.toast(unlock, slot), &"info", HuntToasts.LEARNED_SECONDS)
		_play_learned_cue()
		# BE phase D4 (GDD §2 tip 7): the first active ability learned after level 1.
		if slot >= 0 and _tips != null:
			_tips.show_tip(Tips.TIP_ABILITY)
		if skill != null:
			_known_skills[String(skill.id)] = true
		_fly_ability(unlock, slot)


# Gate D (GDD §16.7 "ability_learned 0.3 s after the jingle", D2's request): the learned cue,
# [constant LEARNED_CUE_DELAY] after the level-up's jingle (at once outside the tree).
func _play_learned_cue() -> void:
	if not is_inside_tree():
		HuntMoments.play_cue(&"ability_learned", &"level_up")
		return
	get_tree().create_timer(LEARNED_CUE_DELAY).timeout.connect(_on_learned_cue_due)


func _on_learned_cue_due() -> void:
	if is_inside_tree():
		HuntMoments.play_cue(&"ability_learned", &"level_up")


# The icon of [param unlock]: its skill's or its passive's.
static func _unlock_icon(unlock: AbilityUnlock) -> Texture2D:
	if unlock == null:
		return null
	if unlock.skill != null:
		return unlock.skill.icon
	return unlock.passive.icon if unlock.passive != null else null


# GDD §16.7: the 32-px icon flies hero → its hotbar slot (0.45 s), which knocks 2 px and sparkles; a passive's flies to
# the SKILL button, which wears NEW.
func _fly_ability(unlock: AbilityUnlock, slot: int) -> void:
	var icon := _unlock_icon(unlock)
	var from := _hero_canvas_point()
	if slot >= 0:
		var slot_view := _sidebar.hotbar().slot_control(slot)
		var to := slot_view.get_global_rect().get_center() if slot_view != null else from
		_hud_flights.fly(icon, from, to, _land_on_slot.bind(slot))
	else:
		var button := _sidebar.commands().button(CommandButtons.COMMAND_SKILLS)
		var to := button.get_global_rect().get_center() if button != null else from
		_hud_flights.fly(icon, from, to, _land_on_skills)


func _land_on_slot(slot: int) -> void:
	var slot_view := _sidebar.hotbar().slot_control(slot)
	if slot_view != null and slot_view.is_inside_tree():
		UiMotion.knock(slot_view, 2)
	_sidebar.hotbar().sparkle(slot)
	_sidebar.commands().set_skill_new(true)


func _land_on_skills() -> void:
	_sidebar.commands().bump(CommandButtons.COMMAND_SKILLS)
	_sidebar.commands().set_skill_new(true)


# The hero's centre on the canvas (the flights' start), else the map area's centre.
func _hero_canvas_point() -> Vector2:
	if _ctx != null and _ctx.world != null and is_instance_valid(_ctx.world) and _ctx.run.player != null:
		return _ctx.world.cell_canvas_rect(_ctx.run.player.cell).get_center()
	return map_area_rect().get_center()


func _on_xp_gained() -> void:
	if _pending_level_ups > 0:
		return
	_refresh_xp(true)


# --- flights to the HUD (DD milestone 20 step 4) ---------------------------------------------------------------------


## The canvas point a flight of [param kind] lands on: the middle of the gold row's number (ReplayBursts.FLY_GOLD),
## the BAG button's centre (FLY_BAG) or the XP bar's centre (FLY_XP); WorldView.NO_TARGET for another kind or while
## the sidebar is not shown. WorldView reads it through set_fly_targets (Hud.bind).
func fly_target(kind: StringName) -> Vector2:
	if _sidebar == null or not _sidebar.is_inside_tree() or not _sidebar.is_visible_in_tree():
		return WorldView.NO_TARGET
	match kind:
		ReplayBursts.FLY_GOLD:
			return _sidebar.header().gold_anchor()
		ReplayBursts.FLY_BAG:
			var bag := _sidebar.commands().button(CommandButtons.COMMAND_BAG)
			if bag != null:
				return bag.get_global_rect().get_center().floor()
		ReplayBursts.FLY_XP:
			return _sidebar.vitals().xp_bar().get_global_rect().get_center().floor()
	return WorldView.NO_TARGET


## The flights still in the air (tests, tools: the HUD shows the run's values once it is 0).
func flights_pending() -> int:
	return _flights.size()


## The XP the bar holds back for orbs still in the air (tests).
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
			if run != null and HeroProgress.has_hero(run) and _pending_level_ups == 0 \
					and _shown_level == HeroProgress.level(run) and HeroProgress.xp(run) - _held_xp - amount >= 0:
				_held_xp += amount
				flight["held"] = true
	_flights[flight_id] = flight


# A flight landed: the gold row counts up, the XP bar fills (with a tick), the BAG button bumps.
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


## Whether [param text] is the core's bag-full line ("Your bag is full: Long Sword stays on the floor.",
## ItemPiles.bag_full_line), which the HUD toasts when it replays. The prefix is read from the core's own line.
static func is_bag_full_line(text: String) -> bool:
	var none: Array[ItemStack] = []
	var prefix := ItemPiles.bag_full_line(none).get_slice(":", 0)
	return not prefix.is_empty() and text.begins_with(prefix + ":")


# The round counter a replayed line belongs to (MessageLog's "round"): the counter after the round it describes; the
# opening batch, which resolves no round, keeps the counter it starts at.
func _event_round() -> int:
	if _batch == null:
		return _shown_round
	return _batch.round_index + (0 if _batch.turn_actors.is_empty() else 1)


# --- free commands and the run's notify signals ----------------------------------------------------------------------


func _on_message_logged(line: String, tone: StringName) -> void:
	_ctx.messages.add(line, tone, log_round())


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
	# BE phase D4: gear changes what the arrows' creatures can do to the hero (before D4 the chip's re-placement asked).
	_edge_arrows.refresh(_free_rect)


# True when the screen shows the simulation's state: no round is resolving and the replay has nothing left to play.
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


# An invalid confirm flashes the cast panel's line 3 in danger with its reason; "no target" and "no valid targets"
# flash the notice the preview already shows, in warning.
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


# --- hotbar hover: caption, cost ghost, heal preview, Targeting's hover preview ----------------------------------------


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


# --- the sidebar's and the map-area HUD's gestures ------------------------------------------------------------------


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


# The boss tracker's Shift+click (or V over it): the boss's Inspect page.
func _on_boss_details(entity_id: int) -> void:
	if _ctx != null and _ctx.windows != null and entity_id != 0:
		_ctx.windows.open_inspect(entity_id, false)


# A quest row's click: the Quest Log on that quest (C4's WindowManager.open_quests).
func _on_objective_quest(quest_id: StringName) -> void:
	if _ctx == null or _ctx.windows == null:
		return
	Audio.play(&"ui_select")
	_ctx.windows.open_quests(quest_id, false)


# A tracker row's right click: the World Map (C4's map opens on [param cell] when it can).
func _on_objective_map(cell: Vector2i) -> void:
	if _ctx == null or _ctx.windows == null:
		return
	if cell.x >= 0:
		_ctx.windows.open_map_at(cell)
	else:
		_on_command(CommandButtons.COMMAND_MAP)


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
		CommandButtons.COMMAND_QUESTS:
			toggle_quests(false)
		CommandButtons.COMMAND_MAP:
			if _ctx.input != null:
				_ctx.input.skip_replay(false)
			if _ctx.windows != null:
				_ctx.windows.toggle_map()
		CommandButtons.COMMAND_MENU:
			if _ctx.dialogs != null:
				_ctx.dialogs.open_escape_menu()


## BE phase C3 (GDD §15.4, §15.7): the Quest Log (L, the QUEST button, a tracker click), through C4's
## WindowManager.toggle_quests. [param by_key] gives it the keyboard.
func toggle_quests(by_key: bool) -> void:
	if _ctx == null or _ctx.windows == null:
		return
	_ctx.windows.toggle_quests(by_key)


func _on_feature_activated(action: StringName) -> void:
	if _ctx == null:
		return
	if _ctx.world_input != null:
		_ctx.world_input.perform(action)


# --- the world drop zone --------------------------------------------------------------------------------------------


func _world_drop_filter(payload: SlotPayload) -> String:
	match payload.kind:
		SlotPayload.KIND_HOTBAR, SlotPayload.KIND_BAG:
			return ""
		SlotPayload.KIND_EQUIP:
			return "Take it off first."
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
	_shown_level = HeroProgress.level(run)
	_shown_xp = HeroProgress.xp(run)
	_shown_floor = run.floor_index


func _refresh_xp(animate: bool) -> void:
	var run := _ctx.run
	if not HeroProgress.has_hero(run):
		return
	var at_max := run.experience != null and run.experience.is_max_level()
	var next := run.experience.xp_for_next() if run.experience != null else 1
	_shown_xp = HeroProgress.xp(run)
	# The bar waits for the XP orbs still flying to it.
	_sidebar.vitals().set_xp(maxi(0, HeroProgress.xp(run) - _held_xp), next, at_max, animate)


func _refresh_regen() -> void:
	var run := _ctx.run
	# One segment a turn of the next point at the hero's regeneration, lit by its store.
	var interval := HudTooltips.regen_interval(run)
	var hero := run.player
	var full := hero == null or hero.stats == null or hero.stats.mana.current >= hero.stats.mana.maximum()
	var since := HudTooltips.regen_since(run) if interval > 0 else 0
	_sidebar.vitals().set_regen(since, interval, interval > 0 and not full)


func _refresh_badges() -> void:
	var run := _ctx.run
	var commands := _sidebar.commands()
	commands.set_points_badge(HeroProgress.points(run))
	var bag := run.player.inventory if run.player != null else null
	commands.set_bag_full(bag != null and bag.is_full())
	var session := HuntStatus.session_of(run)
	var any_ready := false
	if session != null and session.hunt != null and session.hunt.quests != null:
		any_ready = not session.hunt.quests.in_state(Enums.QuestState.READY).is_empty()
	commands.set_quest_ready(any_ready)


# The skills the hero has had since the run started; a new one is auto-placed in an arena run ("Heal added to slot
# 3."). A hunt's bar is its HeroState's: the core places a learned ability and the level-up beat shows it.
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
		if _hunt or not place or _ctx.hotbar.index_of(HotbarModel.KIND_SKILL, id) >= 0:
			continue
		var index := _ctx.hotbar.auto_place(id)
		Overlay.toast(HotbarModel.placed_text(CombatText.def_name(skill), index), &"info")
		if index >= 0:
			_sidebar.hotbar().sparkle(index)


# What the context key does where the hero stands (GDD §15.3 feature chip), computed at idle. BE phase D4: with
# nothing in reach, "[>] Resume travel: 23 steps" while a flag waits.
func _update_feature() -> void:
	_feature = feature_for(_ctx.run)
	if _feature.is_empty():
		_feature = resume_feature()
	_apply_feature()


## BE phase D4 (GDD §4.5, §15.3): the feature chip's "Resume travel: 23 steps" (`>`) while idle with a travel flag the
## hero is not on; {} otherwise.
func resume_feature() -> Dictionary:
	if _ctx == null or _ctx.travel == null or not is_instance_valid(_ctx.travel):
		return {}
	var steps := _ctx.travel.resume_steps()
	if steps <= 0:
		return {}
	return {"text": "Resume travel: %s" % UiFormat.count_noun(steps, "step"), "action": WorldInput.FLAG_ACTION}


## BE phase D4: the travel flag's pennant and arrow (tests, captures).
func flag_marker() -> TravelFlagMarker:
	return _flag_marker


# BE phase D4: the flag moved or cleared: the resume chip follows at idle.
func _on_flag_changed(_cell: Vector2i) -> void:
	if _ctx != null and _ctx.run != null and _replay_idle():
		_update_feature()


# BE phase D4 (GDD §4.5): the flag arrow's click travels to the flag.
func _on_flag_resume() -> void:
	if _ctx != null and _ctx.travel != null:
		_ctx.travel.resume_flag()


# Shows the feature computed last.
func _apply_feature() -> void:
	if _chip == null:
		return
	if _feature.is_empty():
		_chip.clear_feature()
	else:
		_chip.show_feature(_feature["text"], _feature["action"])


## The feature chip's content for the hero's cell (GDD §15.3): {text, action} or {}. A pile under the hero ("Pick up
## Keen Short Bow and 2 more"; "(bag full)"), then what E uses in reach: a POI ("Trade with Marta", "Talk to Huntmaster
## Kessa", "Drink from Elmbrook Spring (cooling 87)", "Inspect the Open Grave", "Camp summary") or a chest ("Open the
## chest"); with two or more things in reach "Interact (2 in reach)". BE phase C3 removed DD's stairs, exit door and
## encounters.
static func feature_for(run: RunSession) -> Dictionary:
	if run == null or run.player == null or run.current_floor == null or not run.player.is_alive() or run.ended:
		return {}
	var hero := run.player
	var dfloor := run.current_floor
	for e: Entity in dfloor.occupancy.at(hero.cell):
		if e.is_pile() and not e.pile.is_empty():
			var first: ItemStack = e.pile[0]
			var label := UiFormat.with_count(CombatText.def_name(first.def), first.count) if first != null else "items"
			if e.pile.size() > 1:
				label += " and %d more" % (e.pile.size() - 1)
			var full := hero.inventory != null and first != null and first.def != null \
					and not first.def.is_currency and hero.inventory.room_for(first.def) <= 0
			return {"text": "Pick up %s%s" % [label, " (bag full)" if full else ""], "action": &"pick_up"}
	var things := PlayActs.reach(run)
	if things.is_empty():
		return {}
	if things.size() > 1:
		return {"text": "Interact (%d in reach)" % things.size(), "action": &"interact"}
	return {"text": PlayActs.chip_text(run, things[0]), "action": &"interact"}


# --- placement in the free rect (GDD §15.3) --------------------------------------------------------------------------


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
	_boss_bar.place(area)
	_objectives.place(area)
	var overlap := _boss_bar.is_showing() and _objectives.rows_rect().intersects(_boss_bar.shown_rect())
	_objectives.set_shown(_hunt and not _aiming and ObjectiveTracker.fits(area) and HuntStatus.tracker_enabled()
			and not overlap and not _exclusive_open())
	var avoid: Array[Rect2] = []
	if _chip.visible:
		avoid.append(_chip.get_global_rect().grow(2.0))
	_edge_arrows.set_avoid(avoid)
	_edge_arrows.set_free(area)
	if _flag_marker != null:
		_flag_marker.set_free(area)


## The toast region (Overlay.set_toast_region: centred in it, the bottom toast on its bottom edge) for the free rect
## [param area] in the map area [param map_rect] on a canvas [param height] px tall: the free rect when it is at least
## TOAST_MIN_FREE wide (narrow toasts wrap; a free rect never holds a docked window), else the map area. The bottom
## edge is H - 37 above a shown feature chip ([param chip_shown]), else H - 16; in the map-area fallback without the
## chip it is lowered, down to H - 4, so the stack starts under the lowest docked window ([param windows_bottom], 0 =
## none) with room for three one-line toasts when the canvas has it.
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


# Whether an exclusive window (the World Map; C4's POI dialogs) holds the map area: the map-area HUD hides under it
# and the banners wait.
func _exclusive_open() -> bool:
	if _ctx == null or _ctx.windows == null or not is_instance_valid(_ctx.windows):
		return false
	return _ctx.windows.is_exclusive_open()


func _on_canvas_resized() -> void:
	if _free_is_map:
		_free_rect = map_area_rect()
	_sidebar.layout_rows()
	_sidebar.in_view().refresh()
	_place_map_elements()


# The free rect's world area on the minimap (a 1-px border_hi rectangle), in cells.
func _update_view_rect() -> void:
	if _ctx == null or _ctx.world == null or not is_instance_valid(_ctx.world) or not _ctx.world.is_inside_tree():
		return
	var to_world := _ctx.world.get_global_transform_with_canvas().affine_inverse()
	var top_left := to_world * _free_rect.position
	var bottom_right := to_world * _free_rect.end
	var cells := Rect2(top_left / WorldView.CELL_SIZE, (bottom_right - top_left) / WorldView.CELL_SIZE)
	if not cells.is_equal_approx(_view_cells):
		_view_cells = cells
		_sidebar.minimap().set_view_rect(cells)


## The look-mode caption from the live keys that fits [param max_width] px as measured by [param measure]
## ([code]func(text: String) -> float[/code], the caption's font, upper case): LOOK_CAPTION if it fits, else
## LOOK_CAPTION_SHORT, else LOOK_CAPTION_KEYS, so the key that leaves look mode always shows.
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
	# A rebind: the caption and the cast panel's key line read the live keys. The hotbar, the command buttons, the
	# feature chip and the In-view list follow it themselves. The quest tracker's setting shows or hides it.
	if key == HuntStatus.QUEST_TRACKER_KEY:
		_place_map_elements()
		return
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
