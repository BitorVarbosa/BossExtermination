class_name ReplayPlayer
extends Node
## Plays the recorded visuals of each resolved round (ARCHITECTURE §9, §16; DECISIONS P1, P2, T6; UI_DESIGN 6.8, 8.1,
## 8.2): it compiles a VisualBatch into beats (BeatCompiler), drives the WorldView's entity views, fog, effects and
## camera through them, and emits every event as it plays, so the HUD's log, bars and toasts change when the picture
## does. The simulation is already ahead and never waits for it; after a batch's last beat every view is reconciled to
## the simulation. A plain Node of dungeon.tscn (%Replay).
##
## The replay owns time. Each batch runs on its own clock in real seconds: a beat starts when the one before it stops
## blocking (plus its wait for the texts that caused it, ReplayBeat.delay), and everything it plays (motions, impacts,
## feedback, fog fades, frees) is a cue at a scaled time on that clock. Advancing the clock fires the due cues in time
## order, so a long frame catches up instead of drifting. A change of speed or fast-forward rescales what is still to
## come, except what is tied to a motion already running: a missile in flight, a walk, a lunge to its apex keep the pace
## the views were given, and so do the impacts on their arrival. Cues never wait for a view's tween or signal: the views
## only animate what they are told, which keeps the picture and the log in step whatever the frame rate.
##
## event_played follows the recorded order exactly (VisualBatch.flattened()): the move wave plays later turns' steps
## early, so an event that played early is held until every event recorded before it has played. Input returns
## (busy_changed(false)) as soon as the last blocking beat ends; a batch's trailing feedback (a death's tint, an XP
## popup) then finishes on its own. When the next batch arrives first, it starts exactly where the previous one stopped
## blocking, so chained steps never stop at a cell centre; the previous batch's events are emitted at once, in order,
## and its trailing cues keep playing on the same clock at their own times (a kill's tint and "+8 XP" are never
## collapsed into one frame by a key pressed during the replay).
##
## Addition (milestone 20 step 3; DECISIONS JU7-JU9; ARCHITECTURE §39.4): the hit feel. The clock holds at an impact
## (the hit-stop): a beat's first hit or kill holds the replay for the longest hold any of its impacts asks
## (VisualTimings.hit_stop_seconds), once per beat, after the frame that plays the impact. While it holds, an advance
## moves no clock (the trailing batches' neither) and the stage holds the views' tweens (ReplayStage.set_held), so the
## whole timeline after the impact shifts by the hold and the views stay in step with it. Holds are whole frames: an
## advance is held when at least half of it is left to hold, so a long frame (or a test's big step) skips a short hold.
## No hold at the Instant speed, in a skip, or with Hit pause off (Settings.HIT_PAUSE, read by bind; a replay bound
## with bind_stage has none until set_hit_pause). Hits also recoil the defender, add the camera's trauma and the
## hero's damage band; kills flash and a vanishing death dissolves; openings move; going down the stairs sinks the hero.
## None of it changes what the simulation settled: the events, their order and the reconciled views are the same.
##
## Addition (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.5): particles. As each visual lands the replay
## throws its burst (ReplayBursts: a hit's sparks, blood or bone by the victim's body or the spell's element, a cast's
## and an area's element, a vanishing death's family burst as its dissolve starts, a corpse's dust, a chest's sparkles,
## a heal's pluses, a level-up's pillar), only where the player sees it and never at the Instant speed
## or in a skip; and the hero's pickups and the XP popups fly to the HUD (ReplayStage.fly): flight_started and
## flight_landed tell the HUD when to hold and show their values, which the simulation already holds.
##
## Addition (milestone 20 step 5; DECISIONS JU12, JU13; ARCHITECTURE §39.6): light and shaders. A fire, lightning or
## holy cast lights its caster, its area's impact and a single victim of such a hit for VisualTimings.cast_light
## (ReplayStage.light_flash); a hit flashes in its element's colour (fire, cold, poison, holy;
## EntityView.hit_flash_color); a blink and a despawn fade by the dissolve's Bayer order (ReplayStage.dither). Only
## where the player sees it, never at the Instant speed or in a skip.
##
## Addition (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4): the loot flare. When a pile holding a Rare or
## better item the party did not drop first comes into view (it spawns in view: an enemy's drop, a chest's overflow, a
## champion's hoard; it enters the field of view; a new floor opens on it; a pile seen before now holds a better find),
## it flares (ReplayStage.loot_flare) and its chime plays (ReplayCues.loot_cue), once per pile per floor: the replay
## keeps the best find shown on each cell of the floor, so a pile replaced by a merge or partly picked up does not flare
## again unless it now holds a better find. At the Instant speed or in a skip: no flare, the chime ranks with the
## pickups for the round's one cue.
##
## Addition (milestone 21 step 4; DECISIONS MJ5; ARCHITECTURE §40.5): blood by the damage. A hit whose burst is its
## victim's matter (blood, green blood, bone chips, globs: ReplayBursts.is_matter) goes to the world as a bleed
## (ReplayStage.bleed) with the share of the victim's max HP it took, read from the HP bar the replay itself drew (the
## HP event before the SHAKE: no core fact), along the blow; only where the player sees the victim; at the Instant speed
## or in a skip without droplets (the heavy hit's decals at once). A death's blood (a corpse's, or a soft body's ichor)
## carries its body, its killing blow (the victim's last blow this floor) and its pool's spread (VisualTimings.pool_spread;
## 0 at once), with a gush where the player sees it.
##
## BE phase C2 (GDD §18.3, §18.4, §18.8): an unseen beat (BeatCompiler: every event unseen, no ANNOUNCE) takes 0 s and
## plays no cue, burst, text, hold or log line: its outcome reaches the views at once ([method _apply_unseen]) and its
## LOG lines are never emitted. The world makes and frees views lazily near the camera; [method bind] adopts and
## forgets them through WorldView.view_adopted and view_released, and an entity without a view is unseen unless its
## cell is in view. A hunt boss (Entity.boss_def) dies with the finale's hold, and its hits on the hero hold 4 frames
## and shake as a crit (GDD §16.4). DD's floor change (the stairs' sink, the curtain, the rebuild and the new floor's
## reveal) is gone; [signal floor_entered] stays declared for its listeners and is never emitted.
##
## BE phase D2 (GDD §16.4-16.10 juice tier 1, §17.9): the hunt's moments. The boss's first sight holds the replay
## 0.10 s on its banner's beat (its wake accent sounds; the HUD shows the banner, the roar and the shake). A boss
## structure shatters: its kill holds whatever kill came before, 24 shards fly in the hunt's colour, the screen shakes
## 0.65 and structure_shatter sounds with the boss's accent. The boss's death throws a double burst of its own element,
## then the victory's world beats run on the replay's clock from its death (GDD §16.10's t): its summons crumble one
## after another from 0.30 s, three waves of motes turn from its colour to gold from 0.30 s, the hero hops twice from
## 0.35 s. Charge's dash crosses its cells at 0.06 s each and kicks up dust on each; the hero's Second Wind shows in
## gold at title size with 24 gold motes; an ability learned throws 24 motes of its school round the hero; a fountain
## drunk raises blue motes, an opened Coin Sack bursts coins, a searched clue site puffs dust. Bound to a hunt, the
## replay owns its HuntSoundscape: the hunt's music and ambience follow what the screen shows (at each catch-up, and
## the stage layers at the stage banner's beat).

## Emitted when the replay starts or stops having blocking beats to play (PlayerInput's gate and command buffer follow
## it).
signal busy_changed(busy: bool)

## Emitted for every event, nested impacts included, at the moment it plays (LOG lines, HP and MANA, CONDITIONS,
## LEVEL_UP, PICKUP, DEATH...); skip_to_end and the Instant speed emit the remaining ones in recorded order.
signal event_played(ev: VisualEvent)

## The last beat of a batch played and all its events were emitted; the views were reconciled, unless the next batch
## is already queued (its end reconciles them, and caught_up follows the last one).
signal batch_finished

## Proposed: A batch starts playing (world tooltips hide; the hint chip hides).
signal batch_started(batch: VisualBatch)

## DD's floor change finished its fade-in. BE has no floors: never emitted (kept for WorldScene's and the HUD's DD
## connections until C3 rewrites the banners).
@warning_ignore("unused_signal")
signal floor_entered(floor_index: int)

## Proposed addition: The last queued batch finished and the views were reconciled: the screen shows the simulation's
## state. batch_finished comes once per batch, also when the next batch is already queued (the simulation is then
## ahead of the picture); a refresh from the simulation belongs here.
signal caught_up

## Addition (DECISIONS JU5; ARCHITECTURE §39.3): a world cue played, at the moment its visual lands, after the fog and
## the speed rules, with the canvas x it pans from (negative: the centre). It goes to Audio as it is emitted.
signal sound_played(cue: StringName, canvas_x: float)

## Addition (DECISIONS JU7; ARCHITECTURE §39.4): a hit-stop started: the clock holds [param seconds] from the next
## advance (once per beat; tests count them).
signal hit_stopped(seconds: float)

## Addition (DECISIONS JU11; ARCHITECTURE §39.5): a flight to the HUD left: [param kind] is ReplayBursts.FLY_GOLD,
## FLY_BAG or FLY_XP and [param amount] the gold, items or XP it carries, which the run already holds (the HUD keeps
## showing the old value until [signal flight_landed] with the same [param flight_id], or until the next batch starts).
signal flight_started(flight_id: int, kind: StringName, amount: int)

## Addition: the flight [param flight_id] reached the HUD (its first particle landed; at once when the world drops
## its particles, a floor change or the Off setting).
signal flight_landed(flight_id: int, kind: StringName, amount: int)


## Proposed addition: At most this many batches finish in one advance (the Instant speed plays a whole queue at once).
const MAX_BATCHES_PER_ADVANCE := 64

## Proposed addition: A hit on the hero taking this fraction of its maximum HP shakes the screen like a crit (UI_DESIGN
## 3.8; since milestone 20, the trauma of a crit).
const KICK_LOSS_FRACTION := 0.25

# How far a floor's reveal is put off when it falls in the advance that rebuilt the floor: it then fires in the next one.
const _DEFER := 0.000001
# Milestone 22 step 2: two cues due within this many seconds are simultaneous and keep the order they were made in
# (DECISIONS JU18: the same round plays the same cue sequence at every speed); a speed change rescales their times, and
# float rounding must not flip a tie (a burn's debuff and its first tick swapped at ×1.5). Far below [constant _DEFER].
const _TIE := 0.000000001

## Proposed addition: When true, _process leaves the clock alone and the owner calls [method advance] (tests,
## captures); the game leaves it false.
var manual_clock: bool = false

# What a cue does when its time comes. SOUND: a world cue of its own (an arrow landing without a hit). FLOOR_CURTAIN:
# the fade to void after the hero sank into the stairs (milestone 20). BURST: a burst of its own (a vanishing death's,
# as its dissolve starts: the cue's sound names the burst, its cell and colour where and how).
enum _Act { PLAY, FREE_VIEW, BLINK_LAND, REVEAL, HIDE, BLAST, SOUND, BURST, HOP }


# One timed action of a batch.
class _Cue:
	var at: float = 0.0
	var seq: int = 0
	var act: int = 0
	var ev: VisualEvent
	var beat: ReplayBeat
	var id: int = 0
	var cells: Array[Vector2i] = []
	var color: Color = Color.WHITE
	# The motion the cue is tied to runs from pin_from (its beat's start) to pin_until (its anchor): once it runs, a
	# change of speed leaves the cue alone up to the anchor, since the views keep the pace they were given.
	var pin_from: float = INF
	var pin_until: float = -INF
	# Where a text is drawn instead of its event's cell (an alert over the cell its walker lands on); NO_CELL: the event's.
	var cell: Vector2i = ReplayStage.NO_CELL
	# SOUND: the world cue it plays.
	var sound: StringName = &""
	# The hit-stop it starts when it fires (its beat's longest; 0 for none).
	var hold: float = 0.0
	# BE phase D2: BURST: the share of its burst's count it throws.
	var amount: float = 1.0


# A batch waiting to play, already compiled.
class _Pending:
	var batch: VisualBatch
	var beats: Array[ReplayBeat] = []
	var blocking: bool = false
	var chained: bool = false


# A batch playing (or trailing: past its last blocking beat, its feedback still to play while the next one plays): its
# beats, clock, cue timeline and the bookkeeping of what it has shown and emitted.
class _Playback:
	var batch: VisualBatch
	var beats: Array[ReplayBeat] = []
	var chained: bool = false
	var next_beat: int = 0
	var last_blocking_beat: int = -1
	var clock: float = 0.0
	var next_beat_at: float = 0.0
	var blocking_until: float = 0.0
	var last_at: float = 0.0
	var cues: Array = []
	var seq: int = 0
	var flat: Array[VisualEvent] = []
	var flat_index: Dictionary[int, int] = {}
	var played: PackedByteArray = PackedByteArray()
	var released: int = 0
	var first_beat: Dictionary[int, int] = {}
	var last_beat: Dictionary[int, int] = {}
	var entering: Dictionary[int, bool] = {}
	var leaving: Dictionary[int, bool] = {}
	var seen: Dictionary[int, bool] = {}
	var blasts: Dictionary[int, Array] = {}
	var number_hidden: Dictionary[int, bool] = {}
	var hp_loss: Dictionary[int, float] = {}
	var numbers_on: bool = true
	# The motion of the latest blocking beat: from its start to its anchor, or to the end of a blink's or a floor's
	# fade-in once that started (the pivot of a rescale: what runs keeps its pace).
	var motion_from: float = INF
	var motion_until: float = -INF
	# At the Instant speed (or a skip), the batch's loudest world cue so far, played once when it finishes (UI_DESIGN
	# 32.3: a kill over a hit over a step), its rank and its canvas x.
	var loudest: StringName = &""
	var loudest_rank: int = 0
	var loudest_x: float = -1.0
	# Whether a kill of this batch already took the kill's hold (JU7: once per round).
	var kill_held: bool = false
	# BE phase D2: when the hunt boss died in this batch (its DEATH cue's time; -1: it did not), and how many of its
	# summons crumbled since.
	var boss_death_at: float = -1.0
	var crumbles: int = 0
	# BE phase E2 (GDD §16.7 "Several at once"): per entity, the batch's LEVEL_UP events still to play and the levels
	# played so far (one pillar and "Level 9! ×2" on the last).
	var level_ups_left: Dictionary[int, int] = {}
	var level_streak: Dictionary[int, int] = {}


var _stage: ReplayStage = ReplayStage.new()
var _run: RunSession
var _timings: VisualTimings = VisualTimings.defaults()
var _speed: float = 1.0
var _fast: bool = false
var _chained: bool = false
var _queue: Array[_Pending] = []
var _play: _Playback
# Finished batches whose trailing cues still play, on their own clocks advanced with the playing one.
var _trailing: Array[_Playback] = []
var _busy: bool = false
var _stepping: bool = false
var _skipping: bool = false
var _skip_requested: bool = false
# The real seconds the current advance covers: a tween a cue starts during it runs from the frame's start, so the
# motions it starts get the part of the frame before the cue added to their duration (see _lead).
var _frame_delta: float = 0.0
# Counts the advances (a floor's reveal waits for the advance after its rebuild).
var _step_serial: int = 0
# The pin _start_beat stamps on the cues it makes (see _Cue.pin_from).
var _pin_from: float = INF
var _pin_until: float = -INF
# The HP the screen shows per entity id (the last HP event played; spawns start from the simulation).
var _hp: Dictionary[int, Vector2] = {}
# The ids that have a view (created by a SPAWN, dropped by a DESPAWN, a vanishing DEATH or a floor change).
var _views: Dictionary[int, bool] = {}
# Whether each view is shown now (inside the field of view, or remembered): set at its spawn and by the fades of
# entering and leaving, and synchronised with the simulation when the last queued batch ends.
var _shown: Dictionary[int, bool] = {}
# The stairs and exits of the floor whose first sight already played the floor-clear jingle (forgotten at a rebuild).
var _announced: Dictionary[int, bool] = {}
# The footsteps' floor family of each biome id (ReplayCues.floor_family_of its main floor).
var _floor_families: Dictionary[StringName, StringName] = {}
# The hit-stop (DECISIONS JU7): whether it is on, what is left of the hold, and whether the stage holds the views.
var _hit_pause: bool = false
var _hold_left: float = 0.0
var _held: bool = false
# The flights to the HUD (DECISIONS JU11): the last flight id given.
var _flight_serial: int = 0
# Milestone 21 step 3 (DECISIONS MJ4): the best find (Enums.Rarity of the items the party did not drop) the player was
# last shown in the pile on each cell of the floor; a pile flares only for a find better than this (forgotten at a
# rebuild; a cell whose pile is gone is forgotten at the next batch).
var _loot_known: Dictionary[Vector2i, int] = {}
# Milestone 21 step 4 (DECISIONS MJ5): each entity's last blow this floor (the direction of the latest SHAKE with one), so
# its death's gush and a champion's second pool go along the killing blow (dropped at its death and with the floor).
var _blows: Dictionary[int, Vector2] = {}
# BE phase D2: the hunt's music and ambience (null outside a hunt, and on a replay bound with bind_stage).
var _soundscape: HuntSoundscape = null


func _process(delta: float) -> void:
	if not manual_clock:
		advance(delta)
	if _soundscape != null:
		_soundscape.advance(delta)


## Proposed: The world it drives and the run it reconciles to; null timings means VisualTimings.defaults(). Reads
## Settings.ANIMATION_SPEED (at the first bind) and follows Settings.changed. WorldScene calls it after
## RunSession.start(). A rebind forgets the queued batches and the views of the earlier binding.
func bind(world: WorldView, run: RunSession, visual_timings: VisualTimings = null) -> void:
	bind_stage(ReplayWorldStage.new(world) if world != null else ReplayStage.new(), run, visual_timings)
	# BE (GDD §18.8): the views the world makes and frees lazily are adopted and forgotten like a SPAWN's.
	if world != null:
		if not world.view_adopted.is_connected(_on_view_adopted):
			world.view_adopted.connect(_on_view_adopted)
		if not world.view_released.is_connected(forget_view):
			world.view_released.connect(forget_view)
	# The speed belongs to the replay, not to the binding: it is read from the Settings at the first bind and then
	# follows Settings.changed, so a rebind (a test redrawing its world) keeps a speed set with set_animation_speed.
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
		set_animation_speed(_setting_speed())
		set_hit_pause(_setting_hit_pause())
	# BE phase D2 (GDD §17.9): a hunt's music and ambience follow the hero, the clock and the boss from here.
	_soundscape = HuntSoundscape.for_run(run) if world != null else null
	if _soundscape != null:
		_soundscape.start()


## BE phase D2: the hunt's soundscape this replay drives (null outside a hunt).
func soundscape() -> HuntSoundscape:
	return _soundscape


## Proposed addition: Binds the replay to [param stage] instead of a WorldView (tests use a recording stage, tools a
## null one) and [param run]; forgets every batch and view of an earlier binding. It does not read the Settings.
func bind_stage(stage: ReplayStage, run: RunSession, visual_timings: VisualTimings = null) -> void:
	_end_hold()
	_stage = stage if stage != null else ReplayStage.new()
	_run = run
	_timings = visual_timings if visual_timings != null else VisualTimings.defaults()
	_queue.clear()
	_play = null
	_trailing.clear()
	_hp.clear()
	_views.clear()
	_shown.clear()
	_announced.clear()
	_loot_known.clear()
	_blows.clear()
	_soundscape = null
	_skip_requested = false
	_stage.set_timings(_timings)
	_update_busy()


## Plays [param batch] now, or after the batches already queued (WorldScene connects RunSession.round_resolved here).
## It never plays anything during the call: the next [method advance] (the next frame) starts it.
func play(batch: VisualBatch) -> void:
	if batch == null:
		return
	var pending := _Pending.new()
	pending.batch = batch
	pending.chained = _chained
	pending.beats = BeatCompiler.compile(batch, _hero_id(), _timings, _chained)
	for beat: ReplayBeat in pending.beats:
		pending.blocking = pending.blocking or beat.blocking
	_queue.append(pending)
	if not _stepping:
		_update_busy()


## Whether blocking beats remain, queued batches included.
func is_busy() -> bool:
	if _play != null and _blocking_left(_play):
		return true
	for pending: _Pending in _queue:
		if pending.blocking:
			return true
	return false


## ×2.5 on what is still to come while [param on] (a buffered command, a held move key, travel, run or rest: UI_DESIGN
## 6.8). It takes effect at once, inside the beat playing too, except on a motion already running: a missile in flight,
## a walk or a lunge to its apex keeps the pace it started with and its impacts stay on its arrival; its trailing
## feedback and every later beat are scaled. A chained batch plays ×2.5 whether it is on or not (see
## [method set_chained]), never ×6.25.
func set_fast_forward(on: bool) -> void:
	if on == _fast:
		return
	var was_fast := _fast
	_fast = on
	_rescale_all(was_fast, _speed)


## Finishes every queued batch at once: motions complete, the remaining numbers and popups spawn at their positions, the
## remaining events are emitted in order and the bars take their final values (6.8: an aimed skill, the descend prompt,
## the leave dialog, look, map). Batches queued by a listener during the skip play normally afterwards.
func skip_to_end() -> void:
	_end_hold()
	if _stepping:
		_skip_requested = true
		return
	_stepping = true
	_drain(_queue.size() + (1 if _play != null else 0))
	_skip_requested = false
	_stepping = false
	_update_busy()


## 1.0 (Normal), 1.5 (Fast) or 0.0 (Instant: each batch's end state at once, still spawning its numbers and emitting its
## log lines). A change applies to what is still to come, as [method set_fast_forward].
func set_animation_speed(factor: float) -> void:
	var value := maxf(factor, 0.0)
	if is_equal_approx(value, _speed):
		return
	var was_speed := _speed
	_speed = value
	if _speed <= 0.0:
		_end_hold()
	_rescale_all(_fast, was_speed)


## Addition (DECISIONS JU7; Settings.HIT_PAUSE): turns the hit-stop on or off; off ends a hold at once. [method bind]
## sets it from the Settings and follows them; a replay bound with [method bind_stage] starts with it off.
func set_hit_pause(on: bool) -> void:
	_hit_pause = on
	if not on:
		_end_hold()


## Addition: whether the hit-stop is on.
func hit_pause() -> bool:
	return _hit_pause


## Addition (tests): whether the clock holds now, or will hold on the next advance.
func is_holding() -> bool:
	return _hold_left > 0.0


## Addition (tests): the seconds of the hold still to come.
func hold_left() -> float:
	return _hold_left


## The (current, maximum) HP the screen shows for entity [param id] (the simulation's values when it has no view).
func displayed_hp(id: int) -> Vector2:
	if _hp.has(id):
		return _hp[id]
	var e := _entity(id)
	if e != null and e.stats != null and e.stats.hp != null:
		return Vector2(e.stats.hp.current, e.stats.hp.maximum())
	return Vector2.ZERO


## Proposed: Move waves use the chained timing while walking, running or travelling, and for a buffered move (UI_DESIGN
## 8.2: LINEAR, 0.25 s base, 10 cells per second). It applies to the batches played from now on (a batch is compiled
## when it is queued). A batch compiled chained plays ×2.5 whether the fast-forward is on or not ("the ×2.5
## fast-forward that is always active while chaining"), so a buffered step is never slower than an isolated one.
func set_chained(on: bool) -> void:
	_chained = on


## Proposed: The timings in use.
func timings() -> VisualTimings:
	return _timings


## Proposed: The divisor applied to every duration now: the animation speed, times the fast-forward factor while it is
## on or while the batch playing is chained (0 at the Instant speed: everything at once).
func time_scale() -> float:
	return _scale_for(_play, _fast, _speed)


## Proposed: Whether the fast-forward is on.
func is_fast_forward() -> bool:
	return _fast


## Proposed addition: Whether move waves use the chained timing.
func is_chained() -> bool:
	return _chained


## Proposed addition: The animation speed (1.0, 1.5, or 0.0 for Instant).
func animation_speed() -> float:
	return _speed


## Proposed addition: Advances the replay clock by [param delta] real seconds and plays what falls due (the node's
## _process calls it every frame unless [member manual_clock]). Re-entrant calls (from a listener) are ignored.
func advance(delta: float) -> void:
	if _stepping:
		return
	_stepping = true
	_step(maxf(delta, 0.0))
	_stepping = false
	_update_busy()


## BE phase B7b: adopts the views of [param ids] made outside the replay with what they show, so their fades, alerts
## and fog rule work like those of the views the SPAWN events made: a hunt's island arrives with no SPAWN (the
## WorldBuilder is silent), so WorldScene builds the views of its entities itself and hands them over here. An id
## without a view, or one already known, is skipped.
func adopt_views(ids: PackedInt32Array) -> void:
	for id: int in ids:
		if id != 0 and not _views.has(id) and _stage.view_cell(id) != ReplayStage.NO_CELL:
			_views[id] = true
			_shown[id] = _stage.is_shown(id)


func _on_view_adopted(id: int) -> void:
	var ids := PackedInt32Array()
	ids.append(id)
	adopt_views(ids)


## Proposed addition: The ids of the entities that have a view, in creation order (tests and tools).
func view_ids() -> PackedInt32Array:
	var out := PackedInt32Array()
	for id: int in _views:
		out.append(id)
	return out


## Proposed addition: The number of batches waiting or playing.
func pending_batches() -> int:
	return _queue.size() + (1 if _play != null else 0)


## Proposed addition: Whether the batch playing draws the noticed "!" and lost "?" of entity [param id]: only when the
## player sees it at some point of the batch (dungeon_ai status: the alerts are recorded even for an enemy that only
## heard the player). The HUD can hide the matching LOG line (it carries the enemy's entity_id) with the same answer.
func shows_alert_of(id: int) -> bool:
	return _play != null and _play.seen.get(id, false)


# The main loop of advance: the trailing batches' feedback, then the current batch to [param delta] later; a batch that
# stopped blocking finishes when it has nothing left to play or when the next one waits (its remaining cues then trail
# on), and the next one starts with the time left over. The last batch finishes once every trailing cue has played.
func _step(delta: float) -> void:
	if _hold_left > 0.0:
		if _hit_pause and not _instant() and not _skip_requested and _hold_left >= delta * 0.5:
			# A held frame: nothing advances, the views hold too (whole frames: see the class notes).
			_hold_left = maxf(_hold_left - delta, 0.0)
			_set_held(true)
			return
		_hold_left = 0.0
	_set_held(false)
	var carry := delta
	_frame_delta = delta
	_step_serial += 1
	_advance_trailing(delta)
	var finished := 0
	while finished < MAX_BATCHES_PER_ADVANCE:
		if _skip_requested:
			_skip_requested = false
			_drain(_queue.size() + (1 if _play != null else 0))
			carry = 0.0
			continue
		if _play == null:
			if _queue.is_empty():
				return
			var waiting: _Pending = _queue.pop_front()
			_begin(waiting, carry)
		else:
			_play.clock += carry
		carry = 0.0
		var p := _play
		if _speed <= 0.0:
			p.clock = INF
		_run_due(p)
		_update_busy()
		if _play != p or _skip_requested:
			continue
		if not (p.next_beat >= p.beats.size() and p.clock >= p.blocking_until):
			return
		var trailing := not p.cues.is_empty()
		if _queue.is_empty() and (trailing or not _trailing.is_empty()):
			return
		if _speed > 0.0:
			# Only the part of this advance after the batch's end carries over: a last batch that waited for older
			# trailing feedback must not start the next one ahead of time.
			var end_point := p.blocking_until if trailing else maxf(p.blocking_until, p.last_at)
			carry = clampf(p.clock - end_point, 0.0, delta)
		if trailing:
			_trailing.append(p)
		_finish(p)
		finished += 1


# Plays the trailing batches' cues that fall due in the next [param delta] seconds and drops those that are done.
func _advance_trailing(delta: float) -> void:
	if _trailing.is_empty():
		return
	for p: _Playback in _trailing.duplicate():
		p.clock = INF if _speed <= 0.0 else p.clock + delta
		_run_cues(p)
		_play_loudest(p)
		if p.cues.is_empty():
			_trailing.erase(p)


# Finishes [param count] batches (the playing one first) at once: every cue fires now, in order, and the motions still
# running complete (the trailing batches' feedback first).
func _drain(count: int) -> void:
	var had := _play != null or not _queue.is_empty() or not _trailing.is_empty()
	_skipping = true
	for p: _Playback in _trailing:
		p.clock = INF
		_run_cues(p)
		_play_loudest(p)
	_trailing.clear()
	var left := count
	while left > 0 and (_play != null or not _queue.is_empty()):
		if _play == null:
			var waiting: _Pending = _queue.pop_front()
			_begin(waiting, 0.0)
		var p := _play
		p.clock = INF
		_run_due(p)
		if _play == p:
			_finish(p)
		left -= 1
	if had:
		_stage.finish_motions()
	_skipping = false


# Starts playing [param pending] with [param clock] seconds already elapsed.
func _begin(pending: _Pending, clock: float) -> void:
	var p := _Playback.new()
	p.batch = pending.batch
	p.beats = pending.beats
	p.chained = pending.chained
	p.clock = clock
	p.flat = pending.batch.flattened()
	var hero_id := _hero_id()
	for i in p.flat.size():
		p.flat_index[p.flat[i].get_instance_id()] = i
		if p.flat[i].kind == Enums.VisualKind.LEVEL_UP:
			var who := p.flat[i].entity_id if p.flat[i].entity_id != 0 else hero_id
			p.level_ups_left[who] = p.level_ups_left.get(who, 0) + 1
	p.played.resize(p.flat.size())
	for i in p.beats.size():
		if p.beats[i].blocking:
			p.last_blocking_beat = i
	p.numbers_on = _numbers_on()
	_play = p
	_plan_visibility(p)
	batch_started.emit(p.batch)


# Which views enter or leave the field of view in [param p]'s batch, and the first and last beat of every subject
# (UI_DESIGN 8.1 step 5). A floor change rebuilds everything behind its curtain instead.
func _plan_visibility(p: _Playback) -> void:
	for i in p.beats.size():
		for id: int in p.beats[i].subject_ids():
			if not p.first_beat.has(id):
				p.first_beat[id] = i
			p.last_beat[id] = i
	# A view made outside the replay (a test or a tool redrawing its world by hand) is adopted with what it shows, so
	# its fades, alerts and fog rule work like those of the views the SPAWN events made.
	for id: int in p.first_beat:
		if not _views.has(id) and _stage.view_cell(id) != ReplayStage.NO_CELL:
			_views[id] = true
			_shown[id] = _stage.is_shown(id)
	for id: int in _views:
		var e := _entity(id)
		var after := _shown_after(e)
		var before: bool = _shown.get(id, after)
		p.seen[id] = before or after
		if after and not before:
			p.entering[id] = true
		elif before and not after and e != null and e.life != Enums.LifeState.REMOVED:
			p.leaving[id] = true


# Fires the cues and starts the beats of [param p] that are due at its clock, in time order (cues first on a tie: they
# were scheduled by earlier beats).
func _run_due(p: _Playback) -> void:
	while _play == p:
		var cue_at := INF
		if not p.cues.is_empty():
			var first: _Cue = p.cues[0]
			cue_at = first.at
		var beat_at := p.next_beat_at if p.next_beat < p.beats.size() else INF
		if cue_at == INF and beat_at == INF:
			return
		if cue_at <= beat_at:
			if cue_at > p.clock:
				return
			var cue: _Cue = p.cues.pop_front()
			_fire(p, cue)
		else:
			if beat_at > p.clock:
				return
			var index := p.next_beat
			p.next_beat += 1
			_start_beat(p, index)


# Fires the cues of the trailing batch [param p] that are due at its clock, in time order (its beats all started).
func _run_cues(p: _Playback) -> void:
	while not p.cues.is_empty():
		var cue: _Cue = p.cues[0]
		if cue.at > p.clock:
			return
		p.cues.pop_front()
		_fire(p, cue)


# Schedules everything beat [param index] of [param p] plays, from its start time: the end of the previous blocking
# beat plus its wait for the texts that caused it.
func _start_beat(p: _Playback, index: int) -> void:
	var beat := p.beats[index]
	var t0 := p.next_beat_at + _sc(beat.delay)
	if index == 0:
		_stage.fog_fade(_dur(_timings.fog_fade))
		# Milestone 21 step 3: a pile shown before (remembered or in view) whose cell the round brings into view, or
		# that now holds a better find, flares as the fog fades.
		_check_loot(p)
	var anchor := t0 + _sc(beat.impact_at)
	if beat.blocking:
		p.motion_from = t0
		p.motion_until = anchor
		_pin_from = t0
		_pin_until = anchor
	for id: int in p.entering:
		if p.first_beat.get(id, 0) == index:
			_cue(p, t0, _Act.REVEAL, null, beat, id)
	# The cues that may hold the clock (DECISIONS JU7): the beat's feedback and impacts.
	var impact_cues: Array[_Cue] = []
	for ev: VisualEvent in beat.feedback:
		impact_cues.append(_cue(p, t0, _Act.PLAY, ev, beat))
	for ev: VisualEvent in beat.motions:
		var motion_cue := _cue(p, t0, _Act.PLAY, ev, beat)
		# BE phase D2 (GDD §16.9): an announcement may hold the replay too (the boss's first sight).
		if ev.kind == Enums.VisualKind.ANNOUNCE:
			impact_cues.append(motion_cue)
	# GDD §18.3: an unseen beat has no landing, blast or landing sound (its teleport lands at once, _apply_unseen).
	match -1 if beat.unseen else int(beat.kind):
		ReplayBeat.Kind.TELEPORT:
			_cue(p, anchor, _Act.BLINK_LAND, beat.motions[0], beat)
		ReplayBeat.Kind.CAST:
			_plan_blast(p, index, anchor)
		ReplayBeat.Kind.PROJECTILE:
			if p.blasts.has(index):
				var blast_cue := _cue(p, anchor, _Act.BLAST, null, beat)
				var area: Array = p.blasts[index]
				var cells: Array = area[0]
				blast_cue.cells.assign(cells)
				blast_cue.color = area[1]
			if _lands_without_hit(beat):
				var landing := _cue(p, anchor, _Act.SOUND, beat.motions[0], beat)
				landing.sound = ReplayCues.ARROW_HIT
				landing.cell = beat.motions[0].to
	# UI_DESIGN 32.4: a chest opened in this beat pops its lid before it goes (its DESPAWN waits for the pop).
	var opened: Dictionary[int, float] = {}
	for k in beat.impacts.size():
		var ev := beat.impacts[k]
		var at := anchor + _sc(beat.impact_times[k])
		if ev.kind == Enums.VisualKind.OPEN:
			opened[ev.entity_id] = at
		elif ev.kind == Enums.VisualKind.DESPAWN and opened.has(ev.entity_id) and not _instant() \
				and not beat.unseen:
			at = maxf(at, opened[ev.entity_id] + _sc(_timings.chest_pop))
		var cell := ReplayStage.NO_CELL
		if BeatCompiler.is_alert(ev):
			var walk := _walk_of(beat, ev.entity_id)
			if walk != null:
				if p.leaving.has(ev.entity_id) and p.last_beat.get(ev.entity_id, -1) == index:
					# It walks out of view: the alert shows as it leaves, over the cell the player last saw it on (its
					# arrival is hidden by the fog, G15).
					at = t0
					cell = ev.to
				else:
					cell = walk.to
		var impact_cue := _cue(p, at, _Act.PLAY, ev, beat)
		impact_cue.cell = cell
		impact_cues.append(impact_cue)
	_plan_hold(p, beat, impact_cues)
	var end := t0
	if beat.blocking:
		end = t0 + maxf(_sc(beat.duration), _sc(beat.impact_at) + _sc(beat.tail))
	for id: int in p.leaving:
		var last: int = p.last_beat.get(id, -1)
		if last == index:
			_cue(p, end, _Act.HIDE, null, beat, id)
		elif last == -1 and index == 0:
			_cue(p, t0, _Act.HIDE, null, beat, id)
	_pin_from = INF
	_pin_until = -INF
	if beat.blocking:
		p.blocking_until = maxf(p.blocking_until, end)
		p.next_beat_at = end
	elif beat.kind == ReplayBeat.Kind.TICK and p.last_blocking_beat >= 0:
		# The hero's tick shows its first numbers before input returns (8.2), also when it waits for its cause.
		p.blocking_until = maxf(p.blocking_until, t0)


# Whether the PROJECTILE [param beat] is an arrow or a thrown supply whose arrival hits nobody (a miss, a dodge, a
# block): it lands with its own sound instead of a hit's (UI_DESIGN 32.2 "Shots").
static func _lands_without_hit(beat: ReplayBeat) -> bool:
	if beat.motions.is_empty():
		return false
	var shot := beat.motions[0]
	if shot.weapon_class != VisualFacts.WEAPON_BOW and shot.weapon_class != VisualFacts.WEAPON_THROW:
		return false
	for ev: VisualEvent in beat.impacts:
		if ev.kind == Enums.VisualKind.SHAKE:
			return false
	return true


# The MOVE of entity [param id] among [param beat]'s motions (a wave's or a move's own step), or null.
static func _walk_of(beat: ReplayBeat, id: int) -> VisualEvent:
	if beat.kind != ReplayBeat.Kind.WAVE and beat.kind != ReplayBeat.Kind.MOVE:
		return null
	for motion: VisualEvent in beat.motions:
		if motion.kind == Enums.VisualKind.MOVE and motion.entity_id == id and not BeatCompiler.is_forced_move(motion):
			return motion
	return null


# A cast with an area (Fireball) bursts over it: on its missile's arrival when the cast's next beat is that missile,
# else when its pulse ends (UI_DESIGN 8.2 "Blast burst"; the area comes from TargetResolver, ARCHITECTURE §17).
func _plan_blast(p: _Playback, index: int, anchor: float) -> void:
	var beat := p.beats[index]
	if beat.motions.is_empty():
		return
	var cast := beat.motions[0]
	var area := _blast_cells(cast)
	if area.size() < 2:
		return
	var next: ReplayBeat = p.beats[index + 1] if index + 1 < p.beats.size() else null
	if next != null and next.kind == ReplayBeat.Kind.PROJECTILE and next.turn == beat.turn \
			and not next.motions.is_empty() and next.motions[0].entity_id == cast.entity_id:
		p.blasts[index + 1] = [area, cast.color]
		return
	var blast_cue := _cue(p, anchor, _Act.BLAST, null, beat)
	blast_cue.cells = area
	blast_cue.color = cast.color


# The area of the CAST [param cast] when its skill's first step has one (more than its aim), else empty.
func _blast_cells(cast: VisualEvent) -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	if _run == null or _run.current_floor == null:
		return none
	var skill := _run.resolve_def(cast.tag) as SkillDef
	if skill == null:
		return none
	return TargetResolver.cells(skill, 0, cast.to, _run.current_floor, cast.from)


# Adds a cue to [param p]'s timeline at [param at], after the cues already there at the same time.
func _cue(p: _Playback, at: float, act: _Act, ev: VisualEvent, beat: ReplayBeat, id: int = 0) -> _Cue:
	var cue := _Cue.new()
	cue.at = at
	cue.seq = p.seq
	p.seq += 1
	cue.act = act
	cue.ev = ev
	cue.beat = beat
	cue.id = id
	cue.pin_from = _pin_from
	cue.pin_until = _pin_until
	var lo := 0
	var hi := p.cues.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		var other: _Cue = p.cues[mid]
		if other.at <= at + _TIE:
			lo = mid + 1
		else:
			hi = mid
	p.cues.insert(lo, cue)
	return cue


# The timeline order: time, then the order the cues were made in.
static func _cue_before(a: _Cue, b: _Cue) -> bool:
	return a.at < b.at - _TIE or (absf(a.at - b.at) <= _TIE and a.seq < b.seq)


# Plays one cue.
func _fire(p: _Playback, cue: _Cue) -> void:
	if cue.at != INF:
		p.last_at = maxf(p.last_at, cue.at)
	match cue.act:
		_Act.PLAY:
			if cue.beat != null and cue.beat.unseen:
				# GDD §18.3: an unseen beat plays no cue and draws nothing; its outcome reaches the views at once.
				_apply_unseen(p, cue)
				_release(p, cue.ev)
				return
			# The sound first: it reads the views as they were before the event (a death frees its view).
			_hear_event(p, cue)
			_play_event(p, cue, _lead(p, cue.at))
			_release(p, cue.ev)
			if cue.hold > 0.0:
				_start_hold(cue.hold)
		_Act.FREE_VIEW:
			_free_view(cue.id)
		_Act.BLINK_LAND:
			_stage.teleport(cue.ev.entity_id, cue.ev.to)
			var fade := _dur(_timings.blink_in)
			# Milestone 20 step 5 (DECISIONS JU13): the blinker comes back through the dissolve's Bayer order.
			_stage.dither(cue.ev.entity_id, false, fade)
			p.motion_until = maxf(p.motion_until, cue.at + fade)
			if _audible(p, cue.ev):
				_hear(p, ReplayCues.BLINK_IN, cue.ev.to)
			# UI_DESIGN 32.5: the blink lands in an arcane ring.
			if _cell_seen(cue.ev.to):
				_burst(ReplayBursts.ARCANE, cue.ev.to)
		_Act.SOUND:
			if _run == null or _run.current_floor == null or _run.current_floor.is_visible(cue.cell):
				_hear(p, cue.sound, cue.cell)
		_Act.REVEAL:
			_stage.set_fogged(cue.id, false, _dur(_timings.view_fade))
			_shown[cue.id] = true
			_announce_way_out(p, cue.id)
			_loot_seen(p, cue.id)
		_Act.HIDE:
			_stage.set_fogged(cue.id, true, _dur(_timings.view_fade))
			_shown[cue.id] = false
		_Act.BLAST:
			if not _instant():
				_stage.blast(cue.cells, cue.color, _dur(_timings.blast_burst))
				# DECISIONS JU8: an area blast in view shakes the screen.
				if _any_visible(cue.cells):
					_stage.camera_trauma(_timings.trauma_blast, Vector2.ZERO)
		_Act.BURST:
			_burst(cue.sound, cue.cell, Vector2.ZERO, cue.color, cue.amount)
		_Act.HOP:
			# BE phase D2 (GDD §16.10): a hop of joy: up toward the cell above and back down.
			if not _instant() and _stage.view_cell(cue.id) != ReplayStage.NO_CELL:
				_stage.bump(cue.id, _stage.view_cell(cue.id) + Vector2i.UP, _dur(_timings.victory_hop_up),
						_dur(_timings.victory_hop_down), _timings.victory_hop_height)


# The picture of one event (FILE_MANIFEST contract 5) at its cue's time; [param lead] as in _lead.
func _play_event(p: _Playback, cue: _Cue, lead: float) -> void:
	var ev := cue.ev
	var beat := cue.beat
	var id := ev.entity_id
	match ev.kind:
		Enums.VisualKind.MOVE:
			_walk(ev, beat, lead)
			# UI_DESIGN 32.5: a push kicks up dust where it starts.
			if BeatCompiler.is_forced_move(ev) and not _unseen(id):
				_burst(ReplayBursts.DUST, ev.from, Vector2(ev.to - ev.from), _dust_tint())
			# BE phase D2 (GDD §16.5): Charge's dash kicks up dust on every cell it leaves, as it leaves it.
			if BeatCompiler.is_dash(ev) and not _unseen(id) and not _instant():
				_dash_dust(p, cue)
		Enums.VisualKind.LUNGE:
			if _instant():
				return
			if ev.tag == VisualEvent.BUMP_TAG:
				_stage.bump(id, ev.to, _dur(_timings.bump_out) + lead, _dur(_timings.bump_back), _timings.bump_distance)
			else:
				_stage.lunge(id, ev.to, _dur(_timings.lunge_out) + lead, _dur(_timings.lunge_return),
						_timings.lunge_length(ev.to - ev.from))
		Enums.VisualKind.PROJECTILE:
			if not _instant():
				var flight := _timings.projectile_seconds(BeatCompiler.distance_px(ev.from, ev.to))
				_stage.projectile(ev.from, ev.to, ev.texture, _dur(flight) + lead)
		Enums.VisualKind.TELEPORT:
			if not _instant():
				_stage.dither(id, true, _dur(_timings.blink_out) + lead)
				if not _unseen(id):
					_burst(ReplayBursts.ARCANE, ev.from)
		Enums.VisualKind.CAST:
			if not _instant():
				var self_cast := BeatCompiler.is_self_cast(ev)
				var pulse := _timings.self_cast if self_cast else _timings.cast_pulse
				_stage.cast_pulse(id, ev.to, ev.color, _dur(pulse) + lead)
				# UI_DESIGN 32.5: the spell's element at its caster, toward its aim.
				if not _unseen(id):
					_burst(ReplayBursts.cast_burst(ev), _cell_of(id, ev.from), Vector2(ev.to - ev.from))
					# Milestone 20 step 5 (DECISIONS JU12): a fire, lightning or holy cast lights its caster.
					_light(_cell_of(id, ev.from), ev.element, _timings.cast_light_reach)
		Enums.VisualKind.SPAWN:
			_spawn(p, ev, beat)
		Enums.VisualKind.DESPAWN:
			_remove(p, id, cue.at, _timings.despawn_fade)
		Enums.VisualKind.DEATH:
			# DECISIONS JU9: the kill confirms with a white flash (Reduce flashing: the danger outline).
			var boss_death := _is_boss(id, ev)
			# BE phase D2 (GDD §16.10): the boss's summons crumble one after another, from 0.30 s after its death.
			var crumble := _crumble_delay(p, id, cue.at)
			if not _instant() and not _unseen(id) and crumble < 0.0:
				_stage.kill_flash(id, _dur(_timings.kill_flash))
				# Milestone 22 step 3 (DECISIONS LV15): a boss falls as hard as the hero does, in a burst of embers.
				if id == _hero_id() or boss_death:
					_stage.camera_trauma(_timings.trauma_death, Vector2.ZERO)
				if boss_death:
					# BE phase D2 (GDD §16.10 t 0): a double burst of the boss's own element.
					var element := _boss_element(id)
					_burst(ReplayBursts.ELEMENTS.get(element, ReplayBursts.EMBERS), _cell_of(id, ev.to), Vector2.ZERO,
							Color.WHITE, 2.0)
					_light(_cell_of(id, ev.to), element if WorldLight.CAST_COLORS.has(element) else &"fire",
							_timings.cast_light_reach * 2.0)
				# BE phase D2 (GDD §16.9 "Structure shattered").
				if _is_structure(id):
					_shatter(id, ev)
				_death_burst(p, cue)
			if boss_death and _hunt_boss_id() == id:
				_boss_finale(p, cue)
			# Milestone 21 step 4 (DECISIONS MJ5): its blood carries its body, its killing blow and its pool's spread,
			# with a gush where the player sees it.
			var blow: Vector2 = _blows.get(id, Vector2.ZERO)
			_blows.erase(id)
			var gush := not _instant() and not _unseen(id)
			if ev.int_value == 1:
				_stage.corpse(id, _dur(_timings.corpse_tint))
			else:
				# BE (GDD §16.4, §11.12): a creature leaves its remains decal where it died in view (no corpse entity).
				if not _unseen(id):
					_stage.blood(id, ev.body, blow, 0.0, gush)
				if crumble >= 0.0:
					_crumble(p, cue, crumble)
				else:
					_vanish(p, id, cue.at)
		Enums.VisualKind.OPEN:
			_stage.set_open(id)
			# DECISIONS JU9: a chest's lid pops, a champion's door shakes.
			if not _instant():
				_stage.open_motion(id, _dur(_timings.chest_pop), 0.0)
				if not _unseen(id):
					_open_burst(cue)
		Enums.VisualKind.LOG:
			# Milestone 22 step 3 (the user's change to DECISIONS LV15; UI_DESIGN 34.4): the boss's first sight is its
			# entrance (the HUD shows its banner at the same beat). BE phase D2: DD's floor boss's line names its boss
			# (target_id); a hunt boss's first sight is its ANNOUNCE (no entrance drop: GDD §16.9).
			if ev.boss:
				_boss_entrance(ev.target_id)
			# BE phase D2 (GDD §16.6 "fountain"): blue motes rise from the drinker.
			elif ReplayCues.is_fountain_line(ev.text) and not _instant():
				_burst(ReplayBursts.MOTES_FOUNTAIN, _cell_of(_hero_id(), Vector2i.ZERO))
		Enums.VisualKind.NUMBER:
			_number(p, ev)
		Enums.VisualKind.POPUP:
			_popup(p, ev, cue.cell)
		Enums.VisualKind.SHAKE:
			_shake(p, ev)
		Enums.VisualKind.FLASH:
			if not _instant():
				# Milestone 20 step 5 (UI_DESIGN 32.7): a white hit flash takes its hit's element colour.
				var color := ev.color
				if color == Color.WHITE:
					color = EntityView.hit_flash_color(_hit_element(beat, ev))
				_stage.flash(id, color, _dur(_timings.hit_flash))
		Enums.VisualKind.HP:
			_set_hp(p, ev)
		Enums.VisualKind.CONDITIONS:
			_stage.set_conditions(id, _condition_ids(id))
		Enums.VisualKind.ATTACH:
			_stage.set_attachment(id, ev.tag, true, _dur(_timings.aura_fade))
		Enums.VisualKind.DETACH:
			_stage.set_attachment(id, ev.tag, false, _dur(_timings.aura_fade))
		Enums.VisualKind.PICKUP:
			_pickup(ev)
			_fly_pickup(ev)
		Enums.VisualKind.LEVEL_UP:
			_level_up(p, ev)
			_unlock_motes(p, cue)
		Enums.VisualKind.IMPACT:
			if not _instant():
				_impact(ev)
		Enums.VisualKind.ANNOUNCE:
			# BE phase D2 (GDD §16.8): a stage's layers come in with its banner.
			if ev.tag == CorruptionClock.STAGE_ID and _soundscape != null:
				_soundscape.refresh_stage()


# DECISIONS CU19 (UI_DESIGN 28.3): the skill's impact sprite on each cell of the IMPACT that is in view, for the blast
# burst's time.
## Addition (milestone 20 step 4): and the element's burst on each cell in view, each its share of the area's.
func _impact(ev: VisualEvent) -> void:
	if _run == null or _run.current_floor == null:
		return
	var shown: Array[Vector2i] = []
	for c: Vector2i in ev.cells:
		if _run.current_floor.is_visible(c):
			shown.append(c)
	var share := ReplayBursts.area_share(shown.size())
	for c: Vector2i in shown:
		_burst(ReplayBursts.impact_burst(ev), c, Vector2.ZERO, Color.WHITE, share)
	# Milestone 20 step 5 (DECISIONS JU12): a fire, lightning or holy area lights itself, from its middle to past its
	# farthest cell in view.
	if not shown.is_empty():
		var middle := Vector2.ZERO
		for c: Vector2i in shown:
			middle += Vector2(c)
		middle /= float(shown.size())
		var centre := Vector2i(middle.round())
		var reach := 0.0
		for c: Vector2i in shown:
			reach = maxf(reach, Vector2(c - centre).length())
		_light(centre, ev.element, reach + WorldView.CAST_LIGHT_REACH)
	var skill := _run.resolve_def(ev.tag) as SkillDef
	if skill == null or skill.impact == null:
		return
	_stage.impact(shown, skill.impact, _dur(_timings.blast_burst))


# A walked cell, a push or a swap: the wave's pace and easing, or move_wave per cell for a forced move.
func _walk(ev: VisualEvent, beat: ReplayBeat, lead: float) -> void:
	if _instant():
		_stage.snap(ev.entity_id, ev.to)
		return
	var forced := BeatCompiler.is_forced_move(ev)
	var cells := maxi(1, Dir8.chebyshev(ev.from, ev.to))
	var per_cell := _timings.move_wave if forced or beat == null else beat.move_seconds
	_stage.walk(ev.entity_id, ev.to, _dur(per_cell * cells) + lead, beat != null and beat.linear and not forced)


# A SPAWN: the view appears with its fade-in and drop, hidden when its cell is out of view; the hero's spawn snaps the
# camera.
func _spawn(p: _Playback, ev: VisualEvent, _beat: ReplayBeat) -> void:
	var id := ev.entity_id
	var e := _entity(id)
	if e == null:
		return
	_stage.spawn(e, ev.to)
	# BE: the world view makes no view far from the camera (lazy views, GDD §18.8): nothing to track then.
	if _stage.view_cell(id) == ReplayStage.NO_CELL and _stage.has_views():
		return
	_views[id] = true
	var shown := _shown_after(e)
	p.seen[id] = shown or p.seen.get(id, false)
	_shown[id] = shown
	_stage.set_fogged(id, not shown)
	if e.stats != null and e.stats.hp != null and not _hp.has(id):
		_hp[id] = Vector2(e.stats.hp.current, e.stats.hp.maximum())
	if _instant():
		_stage.fade_in(id, 0.0, 0.0)
	else:
		_stage.fade_in(id, _dur(_timings.spawn_fade), _timings.spawn_drop)
	if id == _hero_id():
		_stage.follow_hero(id)
		_stage.camera_snap()
	# Milestone 21 step 3 (DECISIONS MJ4): a good pile spawning in view flares now.
	if shown and e.is_pile():
		_loot_seen(p, id)


# A DESPAWN or a vanishing DEATH: the view fades over [param fade] and is freed afterwards (that free is tied to the
# fade the view was given, so a change of speed never moves it).
func _remove(p: _Playback, id: int, at: float, fade: float) -> void:
	if _instant() or fade <= 0.0:
		_free_view(id)
		return
	# Milestone 20 step 5 (DECISIONS JU13): a despawn goes by the dissolve's Bayer order.
	_stage.dither(id, true, _dur(fade))
	_cue(p, at + _sc(fade), _Act.FREE_VIEW, null, null, id)


# A vanishing DEATH (DECISIONS JU9): after the kill flash the view dissolves, and it is freed when the dissolve ends
# (tied to the dissolve it was given, like a fade's free).
func _vanish(p: _Playback, id: int, at: float) -> void:
	if _instant():
		_free_view(id)
		return
	var flash := _sc(_timings.kill_flash)
	_stage.dissolve(id, _dur(_timings.dissolve), _dur(_timings.kill_flash))
	_cue(p, at + flash + _sc(_timings.dissolve), _Act.FREE_VIEW, null, null, id)


func _free_view(id: int) -> void:
	_stage.free_view(id)
	_views.erase(id)
	_shown.erase(id)
	_hp.erase(id)


# Whether the view of entity [param id] is hidden by the fog now: a text over it would show where an unseen thing is
# and what happens to it (DECISIONS G15), so its texts are dropped (the events are still emitted for the log). BE: an
# entity without a view (far from the camera, GDD §18.8) is unseen unless its cell is in view.
func _unseen(id: int) -> bool:
	if id == 0:
		return false
	if _views.has(id):
		return not _shown.get(id, true)
	var e := _entity(id)
	if e == null or e == _run.player or _run.current_floor == null or not _stage.has_views():
		return false
	return not _run.current_floor.is_visible(e.cell)


# GDD §18.3: the outcome of one event of an unseen beat, at once and without drawing: walks and blinks land, spawns
# appear (hidden by the fog), despawns and vanishing deaths free their views, corpses fall, chests open, bars, badges
# and auras take their values. No cue, burst, text, flash, glow, hold or remains.
func _apply_unseen(p: _Playback, cue: _Cue) -> void:
	var ev := cue.ev
	var id := ev.entity_id
	match ev.kind:
		Enums.VisualKind.MOVE:
			_stage.snap(id, ev.to)
		Enums.VisualKind.TELEPORT:
			_stage.teleport(id, ev.to)
		Enums.VisualKind.SPAWN:
			_spawn(p, ev, cue.beat)
		Enums.VisualKind.DESPAWN:
			_free_view(id)
		Enums.VisualKind.DEATH:
			_blows.erase(id)
			if ev.int_value == 1:
				_stage.corpse(id, 0.0)
			else:
				_free_view(id)
		Enums.VisualKind.OPEN:
			_stage.set_open(id)
		Enums.VisualKind.HP:
			_set_hp(p, ev)
		Enums.VisualKind.CONDITIONS:
			_stage.set_conditions(id, _condition_ids(id))
		Enums.VisualKind.ATTACH:
			_stage.set_attachment(id, ev.tag, true, 0.0)
		Enums.VisualKind.DETACH:
			_stage.set_attachment(id, ev.tag, false, 0.0)
		Enums.VisualKind.PICKUP:
			var source := _entity(ev.target_id) if ev.target_id != 0 and _views.has(ev.target_id) else null
			if source != null and source.life != Enums.LifeState.REMOVED:
				_stage.refresh_look(ev.target_id, source)


## BE (GDD §18.8): forgets the view of [param id] the world view freed lazily (WorldView.view_released).
func forget_view(id: int) -> void:
	_views.erase(id)
	_shown.erase(id)
	_hp.erase(id)


# A damage or heal number in its 8.3 style (crits bigger, heals "+15"), unless the setting hides numbers or the fog
# hides its entity (its caption hides with it).
func _number(p: _Playback, ev: VisualEvent) -> void:
	var id := ev.entity_id
	# UI_DESIGN 32.5: a heal rises in green pluses (a particle, so shown whatever the numbers setting).
	if ev.text == "+" and not _unseen(id):
		_burst(ReplayBursts.HEAL, _cell_of(id, ev.to))
	if not p.numbers_on or _unseen(id):
		p.number_hidden[id] = true
		return
	p.number_hidden.erase(id)
	var value := UiFormat.amount(ev.amount)
	var style := FloatingText.STYLE_HIT
	var label := value
	var color := ev.color
	if ev.text == "+":
		style = FloatingText.STYLE_HEAL
		label = "+" + value
	elif ev.int_value == 1:
		style = FloatingText.STYLE_CRIT
		label = value + "!"
	elif not ev.text.is_empty():
		label = ev.text + value
	# UI_DESIGN 32.4: the hits the hero takes are toned to the danger colour.
	if style != FloatingText.STYLE_HEAL and id != 0 and id == _hero_id():
		color = UiPalette.DANGER
	_stage.text(style, label, ev.to, color, id)


# A popup styled by its tag (combat status: words and captions upper-cased), over [param cell] when given (an alert
# over the cell its walker landed on), else over its event's cell. Dropped over an entity the fog hides, and the alert
# of an enemy the player never sees in the batch (dungeon_ai status).
func _popup(p: _Playback, ev: VisualEvent, cell: Vector2i) -> void:
	var id := ev.entity_id
	if _unseen(id):
		return
	var style := FloatingText.STYLE_WORD
	var label := ev.text
	var color := _token(ev.color)
	match ev.tag:
		EnemyBrain.ALERT_TAG:
			if not p.seen.get(id, false):
				return
			style = FloatingText.STYLE_ALERT
			color = UiPalette.WARNING
		CombatText.POPUP_TAG:
			if p.number_hidden.get(id, false):
				return
			style = FloatingText.STYLE_TAG
			label = label.to_upper()
		CombatText.POPUP_CONDITION:
			style = FloatingText.STYLE_CONDITION
		CombatText.POPUP_XP:
			style = FloatingText.STYLE_XP
			color = UiPalette.XP
		_:
			label = label.to_upper()
			# BE phase D2 (GDD §16.4): SECOND WIND in gold at title size (Doto 900, the level-up's style).
			if ReplayCues.is_ward_save(ev):
				style = FloatingText.STYLE_LEVEL_UP
				color = UiPalette.GOLD
	p.number_hidden.erase(id)
	var at := cell if cell != ReplayStage.NO_CELL else ev.to
	_stage.text(style, label, at, color, id)
	# Milestone 20 step 4 (UI_DESIGN 32.5, 32.6): a condition's burst; the XP flies to the XP bar.
	_burst(ReplayBursts.popup_burst(ev), at)
	if ev.tag == CombatText.POPUP_XP:
		var xp := ReplayBursts.xp_of(ev)
		if xp > 0:
			_fly(ReplayBursts.FLY_XP, ReplayBursts.XP_ORBS, at, ReplayBursts.orb_count(xp), null, xp)
	# BE phase D2 (GDD §16.4 "SECOND WIND"): a death ward's save rings out in gold motes.
	if ReplayCues.is_ward_save(ev):
		_burst(ReplayBursts.MOTES_GOLD, at)


# A hit (DECISIONS JU8, JU9): the defender recoils from the blow (a tick, without a blow, keeps the old shake); a hit on
# the hero adds the camera's trauma (a crit's, or a heavy hit's, the old kick's two cases) and draws the damage band on
# the side it came from.
func _shake(p: _Playback, ev: VisualEvent) -> void:
	var id := ev.entity_id
	var crit := ev.int_value == 1
	var direction := Vector2(ev.to - ev.from).normalized()
	var tick := ReplayCues.is_tick(ev) or direction == Vector2.ZERO
	# Milestone 21 step 4 (DECISIONS MJ5; UI_DESIGN 33.5): the share of the victim's max HP this hit took, from the HP
	# bar the replay drew just before it (its HP event), and the blow a death will gush along.
	if not tick:
		_blows[id] = direction
	var burst_id := ReplayBursts.hit_burst(ev)
	var matter := ReplayBursts.is_matter(burst_id)
	if _instant():
		# No droplets at the Instant speed or in a skip; a heavy hit's decals still land, at once.
		if matter and not _unseen(id):
			_stage.bleed(id, ev.body, Vector2.ZERO if tick else direction, _loss_share(p, id), crit, tick, false)
		p.hp_loss.erase(id)
		return
	# UI_DESIGN 32.5: the hit's burst along the blow (sparks, blood, bone, slime, or the spell's element); milestone 21
	# step 4: a body's matter is the world's to throw and leave, by the Blood setting.
	if not _unseen(id):
		if matter:
			_stage.bleed(id, ev.body, Vector2.ZERO if tick else direction, _loss_share(p, id), crit, tick, true)
		else:
			_burst(burst_id, _cell_of(id, ev.to), direction, Color.WHITE, ReplayBursts.amount_of(ev))
		# Milestone 20 step 5 (DECISIONS JU12): a fire, lightning or holy hit lights its victim (not a tick).
		if not tick:
			_light(_cell_of(id, ev.to), ev.element, _timings.cast_light_reach)
	if tick:
		var pattern := _timings.crit_shake_offsets if crit else _timings.shake_offsets
		var strength := absf(pattern[0]) if not pattern.is_empty() else 0.0
		_stage.shake(id, strength, direction, _dur(_timings.shake_step))
	else:
		_stage.recoil(id, ev.from, crit, _dur(_timings.recoil_out), _dur(_timings.recoil_back))
	if id != 0 and id == _hero_id() and not ReplayCues.is_tick(ev):
		var loss: float = p.hp_loss.get(id, 0.0)
		var maximum := displayed_hp(id).y
		var heavy := crit or (maximum > 0.0 and loss >= maximum * KICK_LOSS_FRACTION)
		var trauma := _timings.trauma_crit if heavy else _timings.trauma_hit
		# BE (GDD §16.4): a boss hit shakes as a crit does (0.65).
		if _is_boss(ev.target_id, null):
			trauma = maxf(trauma, _timings.trauma_boss_hit)
		_stage.camera_trauma(trauma, direction)
		_stage.damage_band(-direction, _dur(_timings.damage_band))
	p.hp_loss.erase(id)


# --- Hit-stop (DECISIONS JU7; ARCHITECTURE §39.4; UI_DESIGN 32.4) ---------------------------------------------------


# The hold of [param beat] (its cues that may hold: [param cues]): the longest any of them asks, on the first of them
# that asks one, so the beat holds once.
func _plan_hold(p: _Playback, beat: ReplayBeat, cues: Array[_Cue]) -> void:
	if not _hit_pause or _instant() or beat.unseen:
		return
	var longest := 0.0
	var first: _Cue = null
	for cue: _Cue in cues:
		var seconds := _hold_of(p, beat, cue.ev)
		if seconds <= 0.0:
			continue
		longest = maxf(longest, seconds)
		if first == null or cue.at < first.at:
			first = cue
	if first != null:
		first.hold = longest


# The hold [param ev] asks (0 for none): a hit the player sees (not a tick) by or on the party, a crit's longer; the
# round's first kill the player sees; the hero's death. Other hits, and every hold at the Fast speed, take half;
# VisualTimings.hit_stop_seconds rounds it to whole frames.
func _hold_of(p: _Playback, beat: ReplayBeat, ev: VisualEvent) -> float:
	if ev == null:
		return 0.0
	var fast := _fast or p.chained
	match ev.kind:
		Enums.VisualKind.SHAKE:
			if ReplayCues.is_tick(ev) or not (_sees(p, ev.entity_id) or _sees(p, ev.target_id)):
				return 0.0
			var party := _in_party(ev.entity_id) or _in_party(ev.target_id)
			# BE (GDD §16.4): a boss hit (the boss hits the hero) holds 4 frames.
			if ev.entity_id == _hero_id() and _is_boss(ev.target_id, null):
				return _timings.hit_stop_seconds(_timings.hit_stop_boss_hit, true, _speed, fast)
			var base := _timings.hit_stop_crit if ev.int_value == 1 else _timings.hit_stop_hit
			return _timings.hit_stop_seconds(base, party, _speed, fast)
		Enums.VisualKind.DEATH:
			if ev.entity_id != 0 and ev.entity_id == _hero_id():
				return _timings.hit_stop_seconds(_timings.hit_stop_death, true, _speed, fast)
			# Milestone 22 step 3 (DECISIONS LV15): a boss's death holds the finale's hit-stop (DD's won bout's last kill's).
			if _is_boss(ev.entity_id, ev) and _sees(p, ev.entity_id):
				p.kill_held = true
				return _timings.hit_stop_seconds(_timings.hit_stop_finale, true, _speed, fast)
			# BE phase D2 (GDD §16.9 "Structure shattered: kill hit-stop"): whatever kill held before it.
			if _is_structure(ev.entity_id) and _sees(p, ev.entity_id):
				p.kill_held = true
				return _timings.hit_stop_seconds(_timings.hit_stop_kill, true, _speed, fast)
			if p.kill_held or not _sees(p, ev.entity_id):
				return 0.0
			p.kill_held = true
			var party := _in_party(ev.entity_id) or _in_party(beat.actor_id)
			return _timings.hit_stop_seconds(_timings.hit_stop_kill, party, _speed, fast)
		Enums.VisualKind.ANNOUNCE:
			# BE phase D2 (GDD §16.9 "First sight": hit-stop 0.10 s).
			if ev.tag == BossSpawn.SEEN_ANNOUNCE_ID:
				return _timings.hit_stop_seconds(_timings.hit_stop_first_sight, true, _speed, fast)
	return 0.0


# BE: whether entity [param id] is a boss: the hunt's (Entity.boss_def) or DD's floor boss ([param ev]'s flag).
func _is_boss(id: int, ev: VisualEvent) -> bool:
	if ev != null and ev.boss:
		return true
	var e := _entity(id)
	return e != null and (e.boss_def != null or e.is_boss())


# Whether the player sees entity [param id] in the batch (the hero always): the fog decides what may hold the screen.
func _sees(p: _Playback, id: int) -> bool:
	if id == 0:
		return false
	return id == _hero_id() or p.seen.get(id, false)


# Whether entity [param id] is the hero (BE phase A3: DD's party, the hero, its guild members and its pet).
func _in_party(id: int) -> bool:
	return id != 0 and id == _hero_id()


# A hold of [param seconds] starts after this frame (the longest, never the sum, when one is still to come).
func _start_hold(seconds: float) -> void:
	if not _hit_pause or _instant() or seconds <= 0.0:
		return
	_hold_left = maxf(_hold_left, seconds)
	hit_stopped.emit(seconds)


func _set_held(on: bool) -> void:
	if on == _held:
		return
	_held = on
	_stage.set_held(on)


func _end_hold() -> void:
	_hold_left = 0.0
	_set_held(false)


# Whether any of [param cells] is in the field of view now.
func _any_visible(cells: Array[Vector2i]) -> bool:
	if _run == null or _run.current_floor == null:
		return true
	for c: Vector2i in cells:
		if _run.current_floor.is_visible(c):
			return true
	return false


# Milestone 21 step 4: the share (0 to 1) of entity [param id]'s max HP the hit playing now took: its HP bar's loss
# (the HP event played just before the SHAKE) over the bar's maximum; 0 when the replay drew no loss.
func _loss_share(p: _Playback, id: int) -> float:
	var maximum := displayed_hp(id).y
	if maximum <= 0.0:
		return 0.0
	return clampf(float(p.hp_loss.get(id, 0.0)) / maximum, 0.0, 1.0)


# The HP the screen shows changes now (the bar's loss ghost starts here).
func _set_hp(p: _Playback, ev: VisualEvent) -> void:
	var id := ev.entity_id
	var value := Vector2(ev.amount, ev.bar_maximum())
	if _hp.has(id):
		p.hp_loss[id] = _hp[id].x - value.x
	_hp[id] = value
	_stage.set_hp(id, value.x, value.y)


# A pickup popup over the picker (unless the fog hides it); a partly emptied pile shows what is left.
func _pickup(ev: VisualEvent) -> void:
	var id := ev.entity_id
	if not _unseen(id):
		_stage.text(FloatingText.STYLE_PICKUP, ev.text, _cell_of(id, ev.from), _token(ev.color), id)
	var source := _entity(ev.target_id) if ev.target_id != 0 and _views.has(ev.target_id) else null
	if source != null and source.life != Enums.LifeState.REMOVED:
		_stage.refresh_look(ev.target_id, source)


## Addition (BE phase E2, GDD §16.7): the world's level-up text: "Level 8!", or "Level 9! ×2" for [param levels]
## gained in one batch.
static func level_up_line(level: int, levels: int = 1) -> String:
	return String(TranslationServer.translate(&"Level %d!")) % level + (" ×%d" % levels if levels > 1 else "")


# "Level 4!" rising over the hero (UI_DESIGN 4.22 step 2). BE phase E2 (GDD §16.7 "Several at once"): several levels in
# one batch show one pillar and "Level 9! ×2" with the last of them (the HUD's toast says the same).
func _level_up(p: _Playback, ev: VisualEvent) -> void:
	var id := ev.entity_id if ev.entity_id != 0 else _hero_id()
	var left := maxi(int(p.level_ups_left.get(id, 1)) - 1, 0)
	p.level_ups_left[id] = left
	var levels := int(p.level_streak.get(id, 0)) + 1
	p.level_streak[id] = levels
	if left > 0 or _unseen(id):
		return
	var hero := _entity(id)
	var fallback := hero.cell if hero != null else Vector2i.ZERO
	var cell := _cell_of(id, fallback)
	_stage.text(FloatingText.STYLE_LEVEL_UP, level_up_line(ev.int_value, levels), cell, UiPalette.XP, id)
	# UI_DESIGN 32.5, 32.6: the level-up's pillar of motes and its ring at the hero.
	_burst(ReplayBursts.LEVEL_UP, cell)
	_burst(ReplayBursts.LEVEL_UP_RING, cell)


# --- Particles (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.5; UI_DESIGN 32.5, 32.6) ----------------


# Throws the burst [param burst_id] from [param cell] now (none for an empty id, at the Instant speed or in a skip).
# The callers have already applied the fog rule.
func _burst(burst_id: StringName, cell: Vector2i, direction: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE,
		amount: float = 1.0) -> void:
	if burst_id == &"" or _instant():
		return
	_stage.burst(burst_id, cell, direction, tint, amount)


# Milestone 20 step 5 (DECISIONS JU12): a fire, lightning or holy light flash round [param cell] reaching
# [param reach] cells for VisualTimings.cast_light (other elements light nothing); never at the Instant speed or in a
# skip.
func _light(cell: Vector2i, element: StringName, reach: float) -> void:
	if _instant() or not WorldLight.CAST_COLORS.has(element):
		return
	_stage.light_flash(cell, element, reach, _dur(_timings.cast_light))


# --- Loot (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4; UI_DESIGN 33.4) ------------------------------------


# At the batch's first beat (the fog fading to the round's view): every pile view shown before the batch whose cell is
# in view now, so a remembered pile coming back into view (or one holding a better find since) flares; the entering
# views flare at their REVEAL, the spawned ones at their SPAWN. The cells whose pile is gone are forgotten.
func _check_loot(p: _Playback) -> void:
	if _run == null or _run.current_floor == null:
		return
	var dfloor := _run.current_floor
	for cell: Vector2i in _loot_known.keys():
		if dfloor.occupancy == null or dfloor.occupancy.pile_at(cell) == null:
			_loot_known.erase(cell)
	for id: int in _views.keys():
		if not p.entering.has(id):
			_loot_seen(p, id)


# The pile of [param id] is seen in view now: when the best find it holds (an item the party did not drop, Rare or
# better) is better than what the player was last shown on its cell, it flares and its chime plays (at the Instant
# speed or in a skip, only the chime, ranked for the round's one cue). What it holds becomes what was shown there.
func _loot_seen(p: _Playback, id: int) -> void:
	var e := _entity(id)
	if e == null or not e.is_pile() or e.life == Enums.LifeState.REMOVED or not _views.has(id):
		return
	if _run == null or _run.current_floor == null or not _run.current_floor.is_visible(e.cell):
		return
	var found := LootAura.best_rarity(e, true)
	var known: int = _loot_known.get(e.cell, -1)
	_loot_known[e.cell] = found
	if found < Enums.Rarity.RARE or found <= known:
		return
	_hear(p, ReplayCues.loot_cue(found), e.cell)
	if not _instant():
		_stage.loot_flare(id, found)


# The element of the hit that [param flash] (a FLASH of [param beat]) shows: the SHAKE on the same entity recorded
# just before it (DamageService records the pair), else the beat's first SHAKE on it; &"" for none.
static func _hit_element(beat: ReplayBeat, flash: VisualEvent) -> StringName:
	if beat == null or flash == null:
		return &""
	var first := &""
	var found_first := false
	for list: Array[VisualEvent] in [beat.impacts, beat.feedback, beat.motions]:
		var last := &""
		var seen := false
		for ev: VisualEvent in list:
			if ev == flash:
				if seen:
					return last
				break
			if ev.kind == Enums.VisualKind.SHAKE and ev.entity_id == flash.entity_id:
				last = ev.element
				seen = true
				if not found_first:
					first = ev.element
					found_first = true
	return first


# Whether the player sees [param cell] now (true without a floor: tests and tools).
func _cell_seen(cell: Vector2i) -> bool:
	return _run == null or _run.current_floor == null or _run.current_floor.is_visible(cell)


# The dust's tint: the floor's ambient biome tint, so the stone greys take the biome's colour (UI_DESIGN 32.5).
func _dust_tint() -> Color:
	if _run == null or _run.current_floor == null or _run.current_floor.biomes.is_empty() \
			or _run.current_floor.biomes[0] == null:
		return Color.WHITE
	return _run.current_floor.biomes[0].ambient_tint


# The DEATH of [param cue] (DECISIONS JU9): a corpse falls in a puff of dust now; a vanishing death throws its family's
# burst as its dissolve starts, after the kill flash (a cue of its own on the replay's clock, so the hit-stop holds it).
## Addition (milestone 22 step 3, the user's change to DECISIONS LV15): the colour a boss flashes as it enters.
const BOSS_ENTRANCE_FLASH := Color(1.0, 0.35, 0.25)


# Milestone 22 step 3 (the user's change to DECISIONS LV15: "entrance animation"): the boss [param id] drops into its
# place as it fades in (VisualTimings.boss_entrance, boss_entrance_drop), flashes red, the screen shakes as at a
# champion's roar, embers burst and fire lights round it. Nothing at the Instant speed; its flash follows the view's
# Reduce flashing as every flash does.
func _boss_entrance(id: int) -> void:
	if id == 0 or _instant() or _unseen(id):
		return
	var cell := _cell_of(id, Vector2i.ZERO)
	_stage.fade_in(id, _dur(_timings.boss_entrance), _timings.boss_entrance_drop)
	_stage.flash(id, BOSS_ENTRANCE_FLASH, _dur(_timings.boss_entrance))
	_stage.camera_trauma(_timings.trauma_roar, Vector2.ZERO)
	_burst(ReplayBursts.EMBERS, cell, Vector2.ZERO, Color.WHITE, 2.0)
	_burst(ReplayBursts.WISPS_DARK, cell)
	_light(cell, &"fire", _timings.cast_light_reach * 2.0)


# --- The hunt's moments (BE phase D2; GDD §16.4-16.10) ---------------------------------------------------------------


# The hunt's session (null on DD's arena runs and bare stages).
func _session() -> WorldSession:
	return _run as WorldSession


# The hunt boss's entity id (0 outside a hunt or before it spawned).
func _hunt_boss_id() -> int:
	var session := _session()
	return session.boss_spawn.boss_id if session != null and session.boss_spawn != null else 0


# Whether entity [param id] is a boss structure (a Cursed Graveyard): Entity.structure_def.
func _is_structure(id: int) -> bool:
	var e := _entity(id)
	return e != null and e.structure_def != null


# The element key of the boss [param id]'s own attacks (its basic skill's; shadow for Morvath), &"" when unknown.
func _boss_element(id: int) -> StringName:
	var e := _entity(id)
	var def: BossDef = e.boss_def if e != null else null
	if def == null or def.basic_skill == null:
		return &""
	return VisualFacts.element_of(def.basic_skill)


# GDD §16.9 "Structure shattered": 24 shards in the hunt's colour and a 0.65 shake (the kill's flash and hold, the
# dither and the cue are the death's).
func _shatter(id: int, ev: VisualEvent) -> void:
	var cell := _cell_of(id, ev.to)
	_burst(ReplayBursts.SHARDS, cell, Vector2.ZERO, UiPalette.hunt())
	_stage.camera_trauma(_timings.trauma_structure, Vector2.ZERO)


# The extra delay before the crumble of entity [param id], a summon of the hunt boss dying in a batch where the boss
# died (GDD §16.10: from 0.30 s, 0.05 s apart): -1 for any other death. Counts the crumble.
func _crumble_delay(p: _Playback, id: int, at: float) -> float:
	if p.boss_death_at < 0.0:
		return -1.0
	var e := _entity(id)
	if e == null or not e.is_summon or e.summoner_id != _hunt_boss_id() or e.summoner_id == 0:
		return -1.0
	var due := p.boss_death_at + _sc(_timings.victory_crumble_at + _timings.victory_crumble_gap * p.crumbles)
	p.crumbles += 1
	return maxf(due - at, 0.0)


# A summon crumbling [param extra] seconds after its DEATH's cue: its family burst and its dissolve then.
func _crumble(p: _Playback, cue: _Cue, extra: float) -> void:
	var id := cue.ev.entity_id
	if _instant():
		_free_view(id)
		return
	if not _unseen(id):
		var later := _cue(p, cue.at + extra, _Act.BURST, null, cue.beat, id)
		later.sound = ReplayBursts.death_burst(cue.ev)
		later.cell = _cell_of(id, cue.ev.to)
	_stage.dissolve(id, _dur(_timings.dissolve), extra)
	_cue(p, cue.at + extra + _sc(_timings.dissolve), _Act.FREE_VIEW, null, null, id)


# GDD §16.10 Victory, from the boss's death beat: three waves of motes turning from the boss's colour to gold, and the
# hero's two hops (its summons' crumble is timed by _crumble_delay).
func _boss_finale(p: _Playback, cue: _Cue) -> void:
	p.boss_death_at = cue.at
	p.crumbles = 0
	if _instant():
		return
	var cell := _cell_of(cue.ev.entity_id, cue.ev.to)
	var session := _session()
	var tint: Color = session.boss_def.color if session != null and session.boss_def != null else UiPalette.hunt()
	var waves := maxi(_timings.victory_motes_waves, 1)
	for k in waves:
		var at := cue.at + _sc(_timings.victory_motes_at + _timings.victory_motes_gap * k)
		# 30 motes a wave (MOTES_TINT and MOTES_GOLD throw 24 each at 1.0): the boss's colour gives way to gold.
		var gold := float(k) / float(maxi(waves - 1, 1))
		if gold < 1.0:
			var boss_part := _cue(p, at, _Act.BURST, null, cue.beat, cue.ev.entity_id)
			boss_part.sound = ReplayBursts.MOTES_TINT
			boss_part.cell = cell
			boss_part.color = tint
			boss_part.amount = 1.25 * (1.0 - gold)
		if gold > 0.0:
			var gold_part := _cue(p, at, _Act.BURST, null, cue.beat, cue.ev.entity_id)
			gold_part.sound = ReplayBursts.MOTES_GOLD
			gold_part.cell = cell
			gold_part.amount = 1.25 * gold
	var hero := _hero_id()
	if hero != 0:
		for k in 2:
			_cue(p, cue.at + _sc(_timings.victory_hop_at + _timings.victory_hop_gap * k), _Act.HOP, null, cue.beat,
					hero)


# GDD §16.5: Charge's dash kicks up dust (about 6 motes) on each cell it leaves, as the dasher leaves it.
func _dash_dust(p: _Playback, cue: _Cue) -> void:
	var ev := cue.ev
	var cells: Array[Vector2i] = [ev.from]
	cells.append_array(DashEffect.path(ev.from, ev.to))
	for k in cells.size():
		var dust := _cue(p, cue.at + _sc(_timings.dash_cell * k), _Act.BURST, null, cue.beat, ev.entity_id)
		dust.sound = ReplayBursts.DUST
		dust.cell = cells[k]
		dust.color = _dust_tint()
		dust.amount = _timings.dash_dust


# GDD §16.7: each ability the level-up teaches throws 24 motes of its school round the hero, after the pillar starts.
func _unlock_motes(p: _Playback, cue: _Cue) -> void:
	var session := _session()
	if session == null or session.character == null or _instant():
		return
	var id := cue.ev.entity_id if cue.ev.entity_id != 0 else _hero_id()
	if _unseen(id):
		return
	var level := cue.ev.int_value
	for unlock: AbilityUnlock in AbilityBook.unlocked_between(session.character, level - 1, level):
		var motes := _cue(p, cue.at + _sc(_timings.unlock_motes_at), _Act.BURST, null, cue.beat, id)
		motes.sound = ReplayBursts.MOTES_TINT
		motes.cell = _cell_of(id, session.player.cell if session.player != null else Vector2i.ZERO)
		motes.color = ReplayBursts.school_tint(unlock)


func _death_burst(p: _Playback, cue: _Cue) -> void:
	var ev := cue.ev
	var cell := _cell_of(ev.entity_id, ev.to)
	var burst_id := ReplayBursts.death_burst(ev)
	if ev.int_value == 1:
		_burst(burst_id, cell, Vector2.ZERO, _dust_tint())
		return
	var later := _cue(p, cue.at + _sc(_timings.kill_flash), _Act.BURST, null, cue.beat, ev.entity_id)
	later.sound = burst_id
	later.cell = cell


# An opening (UI_DESIGN 32.5): a chest sparkles in its best item's rarity colour (gold when it held only gold) with a
# few gold sparkles.
func _open_burst(cue: _Cue) -> void:
	var id := cue.ev.entity_id
	var cell := _cell_of(id, cue.ev.to)
	# BE phase D2: a searched clue site puffs dust (the earth brushed aside, clue_inspect).
	if _poi_kind(id) == &"clue":
		_burst(ReplayBursts.DUST, cell, Vector2.ZERO, _dust_tint())
		return
	match _interact_of(id):
		Enums.InteractKind.CHEST:
			_burst(ReplayBursts.CHEST_OPEN, cell, Vector2.ZERO, _chest_color(cue))
			_burst(ReplayBursts.CHEST_GOLD, cell)


# BE phase D2: the POI kind of prop [param id] in the hunt (&"clue" for a clue site), else &"".
func _poi_kind(id: int) -> StringName:
	var session := _session()
	if session == null or session.hunt == null or session.hunt.pois == null:
		return &""
	if session.hunt.pois.state_of(id) is ClueSiteState:
		return &"clue"
	return &""


# The rarity colour of the best item the chest of [param cue] held: the OPEN's own colour (DECISIONS UL1: the items
# fall on the floor, so the core records it there), else its best PICKUP from the chest in its beat, else gold.
func _chest_color(cue: _Cue) -> Color:
	if cue.ev != null and cue.ev.kind == Enums.VisualKind.OPEN and cue.ev.color != Color.WHITE:
		return cue.ev.color
	var best := -1
	var color := UiPalette.GOLD
	if cue.beat == null or _run == null:
		return color
	for ev: VisualEvent in cue.beat.impacts:
		if ev.kind != Enums.VisualKind.PICKUP or ev.target_id != cue.ev.entity_id:
			continue
		var def := _run.resolve_def(ev.tag) as ItemDef if ev.tag != &"" else null
		if def != null and not def.is_currency and def.rarity > best:
			best = def.rarity
			color = ev.color
	return color


# The hero's PICKUP flies to the HUD (DECISIONS JU11): gold as coins to the gold row, an item as its icon to the Bag
# button. Another taker's pickup does not fly (the HUD shows the hero's purse and bag).
func _fly_pickup(ev: VisualEvent) -> void:
	if ev.entity_id == 0 or ev.entity_id != _hero_id():
		return
	var def := _run.resolve_def(ev.tag) as ItemDef if _run != null and ev.tag != &"" else null
	if ReplayCues.item_kind_of(def) == ReplayCues.ITEM_GOLD:
		# BE phase D2 (GDD §16.6): an opened Coin Sack (gold the hero takes from its own bag) bursts its coins first.
		if ev.target_id == ev.entity_id and not _unseen(ev.entity_id):
			_burst(ReplayBursts.CHEST_GOLD, _cell_of(ev.entity_id, ev.from), Vector2.ZERO, Color.WHITE, 2.0)
		_fly(ReplayBursts.FLY_GOLD, ReplayBursts.COINS, ev.from, ReplayBursts.coin_count(ev.int_value), null,
				ev.int_value)
	else:
		_fly(ReplayBursts.FLY_BAG, ReplayBursts.ITEM_ICON, ev.from, 1, ev.texture, ev.int_value)


# Sends a flight of [param kind] to the HUD ([param count] of [param burst_id], or [param texture]'s icon) carrying
# [param amount]; announces it with flight_started when the stage made it fly (not at the Instant speed, in a skip,
# with Particles Off, or without a HUD to fly to: then the HUD shows the value at once).
func _fly(kind: StringName, burst_id: StringName, from_cell: Vector2i, count: int, texture: Texture2D,
		amount: int) -> void:
	if _instant():
		return
	_flight_serial += 1
	var flight_id := _flight_serial
	if _stage.fly(kind, burst_id, from_cell, count, texture, _on_flight_landed.bind(flight_id, kind, amount)):
		flight_started.emit(flight_id, kind, amount)


func _on_flight_landed(flight_id: int, kind: StringName, amount: int) -> void:
	flight_landed.emit(flight_id, kind, amount)


# --- World sound (DECISIONS JU5; ARCHITECTURE §39.3; UI_DESIGN 32.2, 32.3) --------------------------------------------


# The cues of the event [param cue] plays (ReplayCues), at the moment it plays, when the player may hear it.
func _hear_event(p: _Playback, cue: _Cue) -> void:
	var ev := cue.ev
	if ev == null or not _audible(p, ev):
		return
	var sounds := ReplayCues.cues_for(ev, _facts(ev))
	if sounds.is_empty():
		return
	var cell := _sound_cell(ev, cue)
	for sound: StringName in sounds:
		_hear(p, sound, cell)


# Whether the player hears [param ev] (UI_DESIGN 32.3 "Unseen events"): the hero's own events always; an enemy's "!"
# or "?" when its popup shows (the player sees the enemy in the batch); an area's impact when its caster or one of its
# cells is in view; anything else when the fog does not hide its subject now.
func _audible(p: _Playback, ev: VisualEvent) -> bool:
	var id := ev.entity_id
	if id == 0 or id == _hero_id():
		return true
	if BeatCompiler.is_alert(ev):
		return p.seen.get(id, false)
	if ev.kind == Enums.VisualKind.IMPACT and _run != null and _run.current_floor != null:
		for c: Vector2i in ev.cells:
			if _run.current_floor.is_visible(c):
				return true
	return not _unseen(id)


# The facts beside [param ev] that only the replay knows (ReplayCues.Facts): the hero and the party, the floor under
# the hero's step, a pickup's kind, a condition's polarity, the other entity of a bump or an opening, a hit's loss.
func _facts(ev: VisualEvent) -> ReplayCues.Facts:
	var f := ReplayCues.Facts.new()
	var id := ev.entity_id
	# A LEVEL_UP without an entity is the hero's (VisualEvent.level_up's default, as the HUD reads it).
	f.hero = (id != 0 and id == _hero_id()) or (id == 0 and ev.kind == Enums.VisualKind.LEVEL_UP)
	f.party = f.hero
	# BE phase D2: the hunt's boss (its accents and roar).
	var session := _session()
	if session != null and session.boss_def != null:
		f.boss_id = session.boss_def.id
		f.roar = session.boss_def.roar_cue
	match ev.kind:
		Enums.VisualKind.DEATH:
			f.boss = _is_boss(id, ev)
			f.structure = _is_structure(id)
		Enums.VisualKind.POPUP:
			if BeatCompiler.is_alert(ev):
				var e := _entity(id)
				f.cackles = e != null and e.template != null and ReplayCues.CACKLERS.has(e.template.id)
	match ev.kind:
		Enums.VisualKind.MOVE:
			if f.hero:
				f.floor_family = _floor_family(ev.to)
		Enums.VisualKind.LUNGE:
			f.interact = _interact_of(ev.target_id)
		Enums.VisualKind.OPEN:
			f.interact = _interact_of(id)
			f.poi = _poi_kind(id)
		Enums.VisualKind.PICKUP:
			var def := _run.resolve_def(ev.tag) as ItemDef if _run != null and ev.tag != &"" else null
			f.item_kind = ReplayCues.item_kind_of(def)
			f.gold = ev.int_value
			f.own_pickup = id != 0 and ev.target_id == id
		Enums.VisualKind.POPUP:
			if ev.tag == CombatText.POPUP_CONDITION and _run != null and ev.def_id != &"":
				f.condition = ReplayCues.condition_kind_of(_run.resolve_def(ev.def_id) as ConditionDef)
		Enums.VisualKind.HP:
			var maximum := ev.bar_maximum()
			if _hp.has(id) and maximum > 0.0:
				var before: float = _hp[id].x
				f.hp_loss = (before - ev.amount) / maximum
	return f


# Where [param ev]'s sound comes from: a motion's start (the swing, the release, the step), an area's first cell, a
# text's cell, else its subject's cell on the screen.
func _sound_cell(ev: VisualEvent, cue: _Cue) -> Vector2i:
	match ev.kind:
		Enums.VisualKind.MOVE, Enums.VisualKind.LUNGE, Enums.VisualKind.PROJECTILE, Enums.VisualKind.TELEPORT, \
				Enums.VisualKind.CAST:
			return ev.from
		Enums.VisualKind.IMPACT:
			return ev.cells[0] if not ev.cells.is_empty() else _cell_of(ev.entity_id, ev.to)
	if cue.cell != ReplayStage.NO_CELL:
		return cue.cell
	return _cell_of(ev.entity_id, ev.to)


# Plays the world cue [param sound] from [param cell] now, or, at the Instant speed and during a skip, keeps it when it
# is the batch's loudest so far (a jingle always plays).
func _hear(p: _Playback, sound: StringName, cell: Vector2i) -> void:
	var x := _stage.canvas_x(cell) if cell != ReplayStage.NO_CELL else -1.0
	if _instant() and not ReplayCues.is_jingle(sound):
		var loudness := ReplayCues.rank(sound)
		if loudness > p.loudest_rank:
			p.loudest = sound
			p.loudest_rank = loudness
			p.loudest_x = x
		return
	_sound(sound, x)


# The batch's loudest cue kept at the Instant speed, played once.
func _play_loudest(p: _Playback) -> void:
	if p.loudest == &"":
		return
	var sound := p.loudest
	var x := p.loudest_x
	p.loudest = &""
	p.loudest_rank = 0
	_sound(sound, x)


# Asks Audio for [param sound] panned from [param canvas_x] (the centre when negative). A pickup cue left silent plays
# its alias (ReplayCues.ALIASES).
func _sound(sound: StringName, canvas_x: float) -> void:
	var played := sound
	if ReplayCues.ALIASES.has(sound):
		var def := Audio.cue_def(sound)
		if def == null or def.is_silent():
			played = ReplayCues.ALIASES[sound]
	sound_played.emit(played, canvas_x)
	if canvas_x >= 0.0:
		Audio.play_at(played, canvas_x)
	else:
		Audio.play(played)


# The floor-clear jingle when the stairs or the exit of the floor comes into view for the first time.
func _announce_way_out(p: _Playback, id: int) -> void:
	if _announced.has(id):
		return
	var kind := _interact_of(id)
	if kind != Enums.InteractKind.STAIRS_DOWN and kind != Enums.InteractKind.EXIT:
		return
	_announced[id] = true
	_hear(p, ReplayCues.FLOOR_CLEAR, ReplayStage.NO_CELL)


# The footsteps' floor family at [param cell]: its biome's main floor texture (ReplayCues.floor_family_of), cached by
# biome.
func _floor_family(cell: Vector2i) -> StringName:
	if _run == null or _run.current_floor == null:
		return ReplayCues.FLOOR_STONE
	var biome := _run.current_floor.biome_at(cell)
	# BE phase D2 (GDD §16.13 "Steps"): a BE biome's footsteps by its own family.
	if biome != null and ReplayCues.BIOME_FLOORS.has(biome.id):
		return ReplayCues.BIOME_FLOORS[biome.id]
	if biome == null or biome.tiles == null or biome.tiles.floor_textures.is_empty():
		return ReplayCues.FLOOR_STONE
	if not _floor_families.has(biome.id):
		var tiles := biome.tiles
		var texture := tiles.floor_textures[clampi(tiles.floor_main, 0, tiles.floor_textures.size() - 1)]
		_floor_families[biome.id] = ReplayCues.floor_family_of(texture.resource_path if texture != null else "")
	return _floor_families[biome.id]


# How entity [param id] is interacted with (Enums.InteractKind), NONE without one.
func _interact_of(id: int) -> int:
	var e := _entity(id)
	if e == null:
		return Enums.InteractKind.NONE
	return e.interact


# Marks [param ev] played and emits every event whose turn has come, in recorded order.
func _release(p: _Playback, ev: VisualEvent) -> void:
	var index: int = p.flat_index.get(ev.get_instance_id(), -1)
	if index < 0:
		return
	p.played[index] = 1
	while p.released < p.flat.size() and p.played[p.released] == 1:
		var out := p.flat[p.released]
		p.released += 1
		_emit_played(out)


# Emits [param ev] as played, but for an unseen LOG line (GDD §18.3: an unseen beat logs no line; the core stamps a
# line with its turn's flag).
func _emit_played(ev: VisualEvent) -> void:
	if ev.kind == Enums.VisualKind.LOG and not ev.seen:
		return
	event_played.emit(ev)


# The batch is over: the events not yet emitted go out in order, every view snaps to the simulation, and the views'
# field-of-view state is remembered for the next batch. The snap waits while another batch is queued: the simulation
# is then already at that batch's end, and snapping to it would show the next round before it plays (a hold-to-walk
# step would jump a cell ahead); the last queued batch reconciles.
func _finish(p: _Playback) -> void:
	_play_loudest(p)
	while p.released < p.flat.size():
		var out := p.flat[p.released]
		p.released += 1
		_emit_played(out)
	var last := _queue.is_empty()
	if last:
		_stage.reconcile()
		for id: int in _views.keys():
			var e := _entity(id)
			if e == null:
				_views.erase(id)
				_shown.erase(id)
				continue
			_shown[id] = _shown_after(e)
	if _play == p:
		_play = null
	batch_finished.emit()
	if last and _queue.is_empty() and _play == null:
		# BE phase D2: the hunt's music and ambience follow what the screen now shows.
		if _soundscape != null:
			_soundscape.refresh()
		caught_up.emit()


# Whether [param p] still has blocking beats to start or to finish.
func _blocking_left(p: _Playback) -> bool:
	return p.next_beat <= p.last_blocking_beat or p.clock < p.blocking_until


func _update_busy() -> void:
	var live := is_busy()
	if live == _busy:
		return
	_busy = live
	busy_changed.emit(live)


# The divisor of [param p]'s durations for the fast-forward [param fast] and the speed [param speed]: a chained batch
# always plays fast-forwarded (8.2), never twice.
func _scale_for(p: _Playback, fast: bool, speed: float) -> float:
	var chained := p != null and p.chained
	return speed * (_timings.fast_forward if fast or chained else 1.0)


# Rescales the playing and the trailing batches after the fast-forward was [param was_fast] and the speed
# [param was_speed].
func _rescale_all(was_fast: bool, was_speed: float) -> void:
	var all: Array[_Playback] = _trailing.duplicate()
	if _play != null:
		all.append(_play)
	for p: _Playback in all:
		_rescale(p, _scale_for(p, was_fast, was_speed), _scale_for(p, _fast, _speed))


# Rescales what is still to come of [param p] when its time scale changes from [param before] to [param after]. A cue
# tied to a running motion keeps its time up to that motion's anchor and is rescaled from it after (the views keep the
# pace they were given: a missile still lands on its impact); a view's free stays with its fade; the rest is rescaled
# from now.
func _rescale(p: _Playback, before: float, after: float) -> void:
	if before <= 0.0 or after <= 0.0 or is_equal_approx(before, after) or p.clock == INF:
		return
	var factor := before / after
	for item: Variant in p.cues:
		var cue: _Cue = item
		if cue.at <= p.clock or cue.act == _Act.FREE_VIEW:
			continue
		var pivot := p.clock
		if cue.pin_from <= p.clock:
			pivot = maxf(pivot, cue.pin_until)
		if cue.at > pivot:
			cue.at = pivot + (cue.at - pivot) * factor
	p.cues.sort_custom(_cue_before)
	var motion := p.clock
	if p.motion_from <= p.clock:
		motion = maxf(motion, p.motion_until)
	if p.next_beat_at > motion:
		p.next_beat_at = motion + (p.next_beat_at - motion) * factor
	if p.blocking_until > motion:
		p.blocking_until = motion + (p.blocking_until - motion) * factor


# A scheduling time: [param seconds] scaled by the speed and the fast-forward, with the 0.03 s floor (8.1 step 7).
func _sc(seconds: float) -> float:
	return _timings.scaled_by(seconds, time_scale())


# A view animation's duration: as _sc, but 0 while skipping or at the Instant speed.
func _dur(seconds: float) -> float:
	return 0.0 if _instant() else _sc(seconds)


# How much of the current frame passed before [param at]: a tween started now is stepped by the whole frame at its end
# (Godot steps a new tween in its first frame), so it would run ahead of the replay's clock by this much. A motion
# started at [param at] adds it to its duration and ends exactly on its cue: a missile arrives on its impact, a walk
# at its wave's end, not a frame before.
func _lead(p: _Playback, at: float) -> float:
	if _instant() or p.clock == INF:
		return 0.0
	return clampf(at - (p.clock - _frame_delta), 0.0, _frame_delta)


func _instant() -> bool:
	return _skipping or _speed <= 0.0


# Whether entity [param e] is shown once the batch is over, by the rule of RunQueries.perceived_at (G15, ARCHITECTURE
# §7.11, §17): the hero always; anything on a visible cell; out of view, what the player has seen and that cannot walk
# away (corpses, piles, props, features, chests) stays drawn as remembered, a living mover or combatant is hidden. A
# lurker waiting unseen (Entity.lurking, DECISIONS CU9) is hidden wherever it stands.
func _shown_after(e: Entity) -> bool:
	if e == null or e.life == Enums.LifeState.REMOVED:
		return false
	if _run == null or _run.current_floor == null or e == _run.player:
		return true
	if e.lurking:
		return false
	var dfloor := _run.current_floor
	if not dfloor.is_explored(e.cell):
		return false
	if dfloor.is_visible(e.cell):
		return true
	return e.seen and not (e.is_alive() and (e.can_move or e.is_combatant()))


# The cell the screen shows entity [param id] on, else [param fallback].
func _cell_of(id: int, fallback: Vector2i) -> Vector2i:
	var cell := _stage.view_cell(id)
	return cell if cell != ReplayStage.NO_CELL else fallback


# The condition ids whose badges entity [param id] shows, newest first: the order EntityView.set_conditions takes and
# the reconciliation passes (EntityView.condition_ids_of), so the two badges never swap between the replay and the rest.
func _condition_ids(id: int) -> Array[StringName]:
	var out: Array[StringName] = []
	var e := _entity(id)
	if e == null or e.conditions == null or not e.is_alive():
		return out
	var list := e.conditions.instances()
	for i in range(list.size() - 1, -1, -1):
		var inst := list[i]
		if inst != null and inst.def != null:
			out.append(inst.def.id)
	return out


func _entity(id: int) -> Entity:
	if _run == null or _run.registry == null or id == 0:
		return null
	return _run.registry.find_any(id)


func _hero_id() -> int:
	return _run.player.id if _run != null and _run.player != null else 0


# The UI palette token of a popup colour the core mirrors (CombatText.COLOR_*), so a reskinned palette applies.
static func _token(color: Color) -> Color:
	if color.is_equal_approx(CombatText.COLOR_GOLD):
		return UiPalette.GOLD
	if color.is_equal_approx(CombatText.COLOR_MUTED):
		return UiPalette.TEXT_MUTED
	if color.is_equal_approx(CombatText.COLOR_GUARD):
		return UiPalette.GUARD
	if color.is_equal_approx(CombatText.COLOR_XP):
		return UiPalette.XP
	return color


func _numbers_on() -> bool:
	var value: Variant = Settings.get_value(Settings.DAMAGE_NUMBERS)
	if value is bool:
		var on: bool = value
		return on
	return true


func _setting_speed() -> float:
	var value: Variant = Settings.get_value(Settings.ANIMATION_SPEED)
	if value is float or value is int:
		var factor: float = value
		return maxf(factor, 0.0)
	return 1.0


func _setting_hit_pause() -> bool:
	var value: Variant = Settings.get_value(Settings.HIT_PAUSE)
	return value is bool and bool(value)


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.ANIMATION_SPEED:
		set_animation_speed(_setting_speed())
	elif key == Settings.HIT_PAUSE:
		set_hit_pause(_setting_hit_pause())
