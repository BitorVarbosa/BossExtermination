class_name BoutFanfare
extends Node
## A won bout's victory sequence (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6; the user's
## words: "More fanfare when we win a colosseum fight."). DungeonScene starts it as the bout's last kill plays
## (ReplayPlayer.finale_played, whose replay holds that kill VisualTimings.hit_stop_finale) and writes the win when it
## says so ([signal claimed]). Its clock counts real seconds from that kill, the screen's (the frame's delta), so the
## Animation speed never stretches it; the times are VisualTimings' victory_* rows:
##
## | t (s) | What |
## |---|---|
## | 0.30 | the crowd erupts: crowd_roar, the crowd ambience swells +6 dB for 3 s (Audio.swell_ambience), arena_petals rain from the walls in 3 waves of 30, 0.4 s apart |
## | 0.35 | each living fighter hops (KNOCK up 3 px, EntityView.cheer_hop) twice, 0.45 s apart, the hero first and the others 0.08 s after |
## | 0.45 | the banner drops into place as it fades in (Hud.open_victory), fanfare_bout on the Music bus (the music dips under it) |
## | 0.50 | VICTORY lands as a stamp (its dust and ui_stamp 0.08 s later) |
## | 0.60 | the logo's shine crosses VICTORY (0.6 s); a key or a click claims from now on |
## | 0.80 | the purse line counts up (0.5 s); a clean win's bonus is stamped after it |
## | 1.00 | coins (arena_coins, 3 to 12 by the prize) fall onto the sand round the hero, pickup_gold_big as they land |
## | 3.00 | the banner fades out (0.4 s) as the win is written (claimed) and the summary opens |
##
## [method skip] (any key or click from 0.6 s, DungeonScene's input) claims at once. At the Instant speed the short form
## plays: the floor banner's VICTORY (Hud.show_victory, its 1.4 s) with fanfare_bout, then the claim; it can be
## skipped the same way. Settings: Reduce flashing drops the shine (FloorBanner); Particles halves or drops the petals
## and the coins (and the stamps' dust); Interface motion Calm or Off drops the hops and the banner's drop; the volumes
## are the buses'. It never changes what the bout pays or records: the claim is RunDialogs.claim_victory, once.
## Presentation randomness only (the petals' and coins' places: its own unseeded generator, rule 3).

## Emitted once, when the win is to be written: at VisualTimings.victory_claim (the short form: victory_short), or at
## once by [method skip].
signal claimed

## The petals (data/fx/bursts/arena_petals.tres) and the coins (arena_coins.tres).
const PETALS := &"arena_petals"
const COINS := &"arena_coins"
## The crowd's cue, the fanfare (Music bus) and the coins' landing.
const CROWD_CUE := &"crowd_roar"
const FANFARE_CUE := &"fanfare_bout"
const COINS_CUE := &"pickup_gold_big"
## The points along the stands each wave of petals is thrown from (the burst throws 2 from each: 30 a wave; Particles
## Reduced 1 each).
const PETAL_POINTS := 15
## The coins: one for every this much of the prize, at least COINS_MIN and at most COINS_MAX (UI_DESIGN 33.6: 3 to 12).
const COIN_GOLD := 10
const COINS_MIN := 3
const COINS_MAX := 12
## How far round the hero the coins land, in cells (Chebyshev).
const COIN_REACH := 2
## Seconds a coin takes to fall onto the sand (arena_coins: 36 px under gravity 520); its clink plays then.
const COIN_FALL := 0.32

## When true, [method advance] is called by the owner instead of each frame (tests).
var manual_clock: bool = false

var _ctx: DungeonContext = null
var _info: Dictionary = {}
var _timings: VisualTimings = null
var _short: bool = false
var _elapsed: float = 0.0
var _steps: Array[Array] = []
var _next: int = 0
var _playing: bool = false
var _claimed: bool = false
var _skipped: bool = false
var _start_frame: int = -1
var _banner: FloorBanner = null
var _petals_thrown: int = 0
var _coins_thrown: int = 0
var _hops: int = 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func _process(delta: float) -> void:
	if manual_clock or not _playing:
		return
	# The frame that started it (the last kill's) counts from 0: its delta is already spent.
	if Engine.get_process_frames() == _start_frame:
		return
	advance(delta)


## Starts the sequence now (t = 0: the bout's last kill), for [param info] (RunSession.bout_victory: prize,
## clean_bonus) in the dungeon of [param ctx], with [param timings] (null: the defaults); [param short_form] plays the
## Instant speed's short form. A second call does nothing.
func play(ctx: DungeonContext, info: Dictionary, timings: VisualTimings = null, short_form: bool = false) -> void:
	if _playing or _claimed:
		return
	_ctx = ctx
	_info = info.duplicate()
	_timings = timings if timings != null else VisualTimings.defaults()
	_short = short_form
	_elapsed = 0.0
	_next = 0
	_playing = true
	_start_frame = Engine.get_process_frames()
	_steps = _short_steps() if _short else _full_steps()
	_steps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	_run_due()


## Advances the sequence [param delta] seconds and plays what falls due ([method _process] each frame; tests).
func advance(delta: float) -> void:
	if not _playing:
		return
	_elapsed += maxf(delta, 0.0)
	_run_due()


## Claims at once (the player's key or click), from VisualTimings.victory_skip_after on: the steps not yet played are
## dropped (the banner fades out with what it shows). Returns whether it claimed.
func skip() -> bool:
	if not can_skip():
		return false
	_skipped = true
	_claim()
	return true


## Whether a key or a click claims now (playing, not claimed, from victory_skip_after on).
func can_skip() -> bool:
	return _playing and not _claimed and _elapsed >= _timings.victory_skip_after - 0.0001


## Whether the sequence plays (from [method play] to the claim).
func is_playing() -> bool:
	return _playing


## Whether the win was claimed (the claim is emitted once).
func is_claimed() -> bool:
	return _claimed


## Whether the claim came from [method skip].
func was_skipped() -> bool:
	return _skipped


## Whether it plays the short form (the Instant speed).
func is_short() -> bool:
	return _short


## The seconds since the bout's last kill.
func elapsed() -> float:
	return _elapsed


## The banner it drives (null before 0.45 s and in the short form).
func banner() -> FloorBanner:
	return _banner


## How many petals, coins and hops it has thrown so far (tests: the settings).
func counts() -> Dictionary:
	return {"petals": _petals_thrown, "coins": _coins_thrown, "hops": _hops}


## Seeds the presentation generator (the petals' and coins' places; tests and captures).
func set_seed(value: int) -> void:
	_rng.seed = value


## The coins a [param prize] throws: one per [constant COIN_GOLD], from [constant COINS_MIN] to [constant COINS_MAX]
## (a Novice's 31 → 3, a Veteran's 75 → 7, a Champion's 150 → 12).
static func coins_for(prize: int) -> int:
	return clampi(floori(float(prize) / COIN_GOLD), COINS_MIN, COINS_MAX)


## The points of wave [param wave] (of [param waves]) the petals are thrown from along the stands of a floor
## [param size] cells wide and high: [constant PETAL_POINTS] points evenly along the left, front (bottom) and right walls'
## middles (the top stands sit behind the banner, which would hide their petals), each wave shifted along them, each with
## its direction toward the arena's middle. [{at: Vector2, direction: Vector2}] in world pixels.
static func petal_points(size: Vector2i, wave: int, waves: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cell := float(DungeonView.CELL_SIZE)
	var left := cell / 2.0
	var top := cell / 2.0
	var right := (size.x - 0.5) * cell
	var bottom := (size.y - 0.5) * cell
	var width := maxf(right - left, 1.0)
	var height := maxf(bottom - top, 1.0)
	var stands := 2.0 * height + width
	var middle := Vector2((left + right) / 2.0, (top + bottom) / 2.0)
	var phase := (float(wave) / float(maxi(waves, 1)) + 0.5) / float(PETAL_POINTS)
	for k in PETAL_POINTS:
		# Down the left wall, along the front, up the right wall.
		var d := fposmod((float(k) / float(PETAL_POINTS) + phase) * stands, stands)
		var at := Vector2.ZERO
		if d < height:
			at = Vector2(left, top + d)
		elif d < height + width:
			at = Vector2(left + d - height, bottom)
		else:
			at = Vector2(right, bottom - (d - height - width))
		out.append({"at": at.round(), "direction": (middle - at).normalized()})
	return out


# --- The steps -------------------------------------------------------------------------------------------------------


func _full_steps() -> Array[Array]:
	var t := _timings
	var out: Array[Array] = []
	out.append([t.victory_crowd, _erupt])
	for wave in maxi(t.victory_petal_waves, 0):
		out.append([t.victory_crowd + wave * t.victory_petal_gap, _throw_petals.bind(wave)])
	for hop in 2:
		var at := t.victory_hops + hop * t.victory_hop_gap
		out.append([at, _cheer.bind(true)])
		out.append([at + t.victory_hop_party, _cheer.bind(false)])
	out.append([t.victory_banner, _open_banner])
	out.append([t.victory_stamp, func() -> void:
		if _banner != null:
			_banner.stamp_victory()])
	out.append([t.victory_shine, func() -> void:
		if _banner != null:
			_banner.shine_victory(t.victory_shine_time)])
	out.append([t.victory_purse, func() -> void:
		if _banner != null:
			_banner.count_purse(_purse(), t.victory_count_time)])
	out.append([t.victory_purse + t.victory_count_time, func() -> void:
		if _banner != null and _bonus() > 0:
			_banner.stamp_clean()])
	out.append([t.victory_coins, _throw_coins])
	out.append([t.victory_coins + COIN_FALL, func() -> void: Audio.play(COINS_CUE)])
	out.append([t.victory_claim, _claim])
	return out


func _short_steps() -> Array[Array]:
	var out: Array[Array] = []
	out.append([0.0, func() -> void:
		if _hud() != null:
			_hud().show_victory(_info)
		Audio.play(FANFARE_CUE)])
	out.append([_timings.victory_short, _claim])
	return out


# Plays every step due at the clock, in time order, until the claim.
func _run_due() -> void:
	while _playing and _next < _steps.size() and float(_steps[_next][0]) <= _elapsed + 0.0001:
		var step: Array = _steps[_next]
		_next += 1
		(step[1] as Callable).call()


# The crowd erupts: its roar and the ambience's swell.
func _erupt() -> void:
	Audio.play(CROWD_CUE)
	Audio.swell_ambience(_timings.victory_swell_db, _timings.victory_swell)


# A wave of petals from the walls (the overlay's PixelBurst, over the sand and its blood).
func _throw_petals(wave: int) -> void:
	var world := _world()
	if world == null or _ctx.run == null or _ctx.run.current_floor == null:
		return
	var dfloor := _ctx.run.current_floor
	for point: Dictionary in petal_points(Vector2i(dfloor.width, dfloor.height), wave, _timings.victory_petal_waves):
		_petals_thrown += world.bursts().emit(PETALS, point["at"], point["direction"])


# Each living fighter's hop: the hero ([param hero]) or the others. None at Interface motion Calm or Off.
func _cheer(hero: bool) -> void:
	if UiMotion.motion_level() != Settings.MOTION_FULL:
		return
	for view: EntityView in _fighters():
		if view.is_hero == hero:
			view.cheer_hop()
			_hops += 1


func _open_banner() -> void:
	if _hud() != null:
		_banner = _hud().open_victory(_info)
	Audio.play(FANFARE_CUE)


# The coins fall onto free sand round the hero: one per COIN_GOLD of the prize (3 to 12), halved at Particles Reduced,
# none at Off.
func _throw_coins() -> void:
	var world := _world()
	if world == null or _ctx.run == null or _ctx.run.current_floor == null or _ctx.run.player == null:
		return
	var level := int(Settings.get_value(Settings.PARTICLES))
	if level <= Settings.PARTICLES_OFF:
		return
	var count := coins_for(int(_info.get("prize", 0)))
	if level == Settings.PARTICLES_REDUCED:
		count = ceili(count * 0.5)
	var cells := _coin_cells(world, _ctx.run.current_floor, _ctx.run.player.cell)
	if cells.is_empty():
		return
	for i in count:
		var cell: Vector2i = cells[i % cells.size()]
		var at := DungeonView.cell_center(cell) + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(2.0, 10.0))
		_coins_thrown += world.bursts().emit(COINS, at.round())


# The walkable cells round [param hero_cell] (within COIN_REACH) that show no one standing, shuffled.
func _coin_cells(world: DungeonView, dfloor: DungeonFloor, hero_cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in range(-COIN_REACH, COIN_REACH + 1):
		for dx in range(-COIN_REACH, COIN_REACH + 1):
			var c := hero_cell + Vector2i(dx, dy)
			if c == hero_cell or not dfloor.is_walkable(c) or world.displayed_occupant(c) != 0:
				continue
			out.append(c)
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var kept := out[i]
		out[i] = out[j]
		out[j] = kept
	return out


# The win is to be written: once. The staged banner fades out as the summary opens.
func _claim() -> void:
	if _claimed:
		return
	_claimed = true
	_playing = false
	if _banner != null and is_instance_valid(_banner):
		_banner.fade_away()
	claimed.emit()


# The views of the living fighters: the hero, the living members, a living pet.
func _fighters() -> Array[EntityView]:
	var out: Array[EntityView] = []
	var world := _world()
	if world == null or _ctx.run == null:
		return out
	var people: Array[Entity] = []
	if _ctx.run.party != null:
		people = _ctx.run.party.everyone()
		if _ctx.run.party.pet != null and _ctx.run.party.pet.is_alive():
			people.append(_ctx.run.party.pet)
	elif _ctx.run.player != null and _ctx.run.player.is_alive():
		people.append(_ctx.run.player)
	for e: Entity in people:
		var view := world.view_of(e.id)
		if view != null and view.alive:
			out.append(view)
	return out


func _purse() -> int:
	return int(_info.get("prize", 0)) - _bonus()


func _bonus() -> int:
	return int(_info.get("clean_bonus", 0))


func _world() -> DungeonView:
	return _ctx.world if _ctx != null and is_instance_valid(_ctx.world) else null


func _hud() -> Hud:
	return _ctx.hud if _ctx != null and _ctx.hud != null and is_instance_valid(_ctx.hud) else null
