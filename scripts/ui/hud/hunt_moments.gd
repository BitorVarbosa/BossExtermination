class_name HuntMoments
extends RefCounted
## BE phase C3 (GDD §15.3, §16.8, §16.9, §14.2, §14.5): the hunt's announcements as the HUD shows them. Every ANNOUNCE
## the replay plays (ReplayPlayer.event_played, at its beat) or a free command records (WorldSession.announced: a
## rumor's Lair Intel) comes here by its id and becomes banners, toasts, the corruption bar's and the tracker's motion,
## the minimap's pings, the corruption vignette, a camera shake and its cue:
##
## | Id | Shows |
## |---|---|
## | hunt_begins | banner 6 "THE HUNT BEGINS" / the boss's full name in its colour / "1,200 turns before …" (+ EXPERT, HUNTER'S GAMBLE) |
## | stage_changed | banner 3 "STAGE 3 OF 6" (hunt) / the stage line / "800 turns left"; warning toast 3.5 s; the bar's flash and tick pulse; the ripple; trauma 0.30 |
## | corruption_warning | banner 3 "THE WORLD DARKENS" (warn) or "THE END IS NEAR" (danger) / turns left; danger toast 6 s; the ripple; from 90 % the vignette; `toll` at −10 dB (90 %: twice at −4 dB) |
## | region_discovered | banner 5 "Discovered: …" / "biome · Ring r · Levels a-b" (the domain in the hunt's colour) |
## | lair_intel | hunt toast; the tracker's hop and ping; the minimap pings the new Hunt markers; `intel_gain` (+ `jingle_floor_clear` at Intel 3) |
## | quest_ready, quest_done | success toast 2.5 s; the objective tracker |
## | boss_seen | banner 2 "BOSS" / full name / "Lv 15"; the boss bar; the tracker's chip; trauma 0.75; the boss's roar |
## | boss_gate_open | banner 2; the tracker's chip; trauma 0.75 |
## | structure_destroyed | banner 4 "Cursed Graveyard destroyed (1/3)"; the tracker's hop and ping; the minimap ping |
## | boss_phase, boss_undying, undead_wave | hunt toast |
## | boss_slain, corrupted | nothing here: the endings are C5's sequences (WorldScene) |
##
## Cues GDD §17.9 names that the audio content does not ship yet (stage_gong, intel_gain, region_discovered) are
## skipped silently (Audio.has_cue): requested in docs/build/status/c3_hud.md.

## The trauma of each moment (GDD §16.4 "BE events").
const TRAUMA_STAGE := 0.30
const TRAUMA_BOSS := 0.75
## The warning toast's time (GDD §15.3: 75 % / 90 % danger 6.0 s) and the stage toast's (3.5 s).
const WARNING_SECONDS := 6.0
## The quest toasts' line when a quest is turned in.
const QUEST_DONE_LINE := "Quest complete: %s."
## Gate D (GDD §16.8, §17.9): the warnings' `toll`: once at −10 dB for 75 %, twice at −4 dB for 90 %, this far apart.
const TOLL_WARN_DB := -10.0
const TOLL_DANGER_DB := -4.0
const TOLL_GAP := 0.6

var _hud: Hud = null
var _ctx: WorldContext = null
var _hunt_marks: Dictionary[int, bool] = {}


func _init(hud: Hud) -> void:
	_hud = hud


## Binds to [param ctx]'s hunt and remembers the Hunt markers already known (the pings are for new ones).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	_hunt_marks.clear()
	var session := HuntStatus.session_of(ctx.run) if ctx != null else null
	if session != null and session.hunt != null and session.hunt.markers != null:
		for marker: MapMarker in session.hunt.markers.all():
			if marker.hunt:
				_hunt_marks[marker.id] = true


## Shows the moment of the ANNOUNCE [param ev] (any other event is ignored). Returns whether it was a hunt moment.
func play(ev: VisualEvent) -> bool:
	if ev == null or ev.kind != Enums.VisualKind.ANNOUNCE or _hud == null or _ctx == null or _ctx.run == null:
		return false
	var lines := ev.text.split("\n")
	match ev.tag:
		CorruptionClock.HUNT_BEGINS_ID:
			_hunt_begins(lines, ev.int_value)
		CorruptionClock.STAGE_ID:
			_stage(lines, ev.int_value)
		CorruptionClock.WARNING_ID:
			_warning(lines, ev.int_value)
		WorldSession.REGION_ID:
			_region(lines, ev.int_value)
		LairIntel.ANNOUNCE_ID:
			HuntToasts.hunt(ev.text)
			play_cue(&"intel_gain", &"ui_unfold")
			# Gate D (GDD §16.13 "Progress", D2's request): the lair found (Intel 3) adds `jingle_floor_clear`.
			if ev.int_value >= LairIntel.MAX_LEVEL:
				play_cue(&"jingle_floor_clear")
			_hud.refresh_hunt(true)
			_ping_new_markers()
		QuestBook.ANNOUNCE_READY:
			HuntToasts.timed(ev.text, &"success", 2.5)
			_hud.refresh_hunt(true)
		QuestBook.ANNOUNCE_DONE:
			HuntToasts.timed(QUEST_DONE_LINE % ev.text, &"success", 2.5)
			_hud.refresh_hunt(true)
		BossSpawn.SEEN_ANNOUNCE_ID:
			_boss_seen(lines)
		BossGate.ANNOUNCE_ID:
			_hud.floor_banner().show_banner(FloorBanner.KIND_BOSS, {"title": ev.text, "hunt": true})
			_trauma(TRAUMA_BOSS)
			_hud.refresh_hunt(true)
		Structures.ANNOUNCE_ID:
			_hud.floor_banner().show_banner(FloorBanner.KIND_STRUCTURE, {"title": ev.text, "hunt": true})
			_hud.refresh_hunt(true)
			if ev.to.x >= 0:
				_hud.sidebar().minimap().ping(ev.to)
		PhasePassive.ANNOUNCE_ID, DeathWardPassive.ANNOUNCE_ID, WorldDirector.WAVE_ANNOUNCE_ID:
			HuntToasts.hunt(ev.text)
			_hud.refresh_hunt(false)
		_:
			return false
	return true


func _hunt_begins(lines: PackedStringArray, flags: int) -> void:
	var sub := lines[2] if lines.size() > 2 else ""
	var chips := PackedStringArray()
	if flags & CorruptionClock.FLAG_EXPERT:
		chips.append("EXPERT")
	if flags & CorruptionClock.FLAG_GAMBLE:
		chips.append("HUNTER'S GAMBLE")
	if not chips.is_empty():
		sub += " · " + " · ".join(chips)
	_hud.floor_banner().show_banner(FloorBanner.KIND_HUNT, {"title": lines[0], "hunt": true,
			"line": lines[1] if lines.size() > 1 else "", "line_hunt": true, "sub": sub})


func _stage(lines: PackedStringArray, stage: int) -> void:
	_hud.floor_banner().show_banner(FloorBanner.KIND_STAGE, {"title": lines[0], "hunt": true,
			"line": lines[1] if lines.size() > 1 else "", "sub": lines[2] if lines.size() > 2 else ""})
	var session := HuntStatus.session_of(_ctx.run)
	var stages := session.clock.stages if session != null and session.clock != null else CorruptionClock.STAGES
	HuntToasts.timed(CorruptionClock.STAGE_TOAST % [stage, stages], &"warning", HuntToasts.STAGE_SECONDS)
	_hud.sidebar().corruption().flash_stage(stage)
	_hud.corruption_fx().ripple()
	_trauma(TRAUMA_STAGE)
	play_cue(&"stage_gong")
	_hud.refresh_hunt(false)


func _warning(lines: PackedStringArray, percent: int) -> void:
	var danger := percent >= 90
	var title := lines[0] if lines.size() > 0 else ""
	var left := lines[1] if lines.size() > 1 else ""
	_hud.floor_banner().show_banner(FloorBanner.KIND_WARNING, {"title": title,
			"tone": &"danger" if danger else &"warn", "sub": left})
	HuntToasts.timed("%s: %s." % [title.capitalize(), left] if not left.is_empty() else title.capitalize(), &"danger",
			WARNING_SECONDS)
	_hud.corruption_fx().ripple()
	if danger:
		_hud.corruption_fx().set_vignette(true)
	_trauma(TRAUMA_STAGE)
	_toll(TOLL_DANGER_DB if danger else TOLL_WARN_DB)
	if danger and _hud.is_inside_tree():
		_hud.get_tree().create_timer(TOLL_GAP).timeout.connect(_toll.bind(TOLL_DANGER_DB))
	_hud.refresh_hunt(false)


func _region(lines: PackedStringArray, domain: int) -> void:
	_hud.floor_banner().show_banner(FloorBanner.KIND_REGION, {"title": lines[0] if lines.size() > 0 else "",
			"hunt": domain == 1, "sub": lines[1] if lines.size() > 1 else ""})
	play_cue(&"region_discovered", &"encounter_chime")
	_hud.sidebar().header().refresh()


func _boss_seen(lines: PackedStringArray) -> void:
	_hud.floor_banner().show_banner(FloorBanner.KIND_BOSS, {"kicker": lines[0] if lines.size() > 0 else "BOSS",
			"title": lines[1] if lines.size() > 1 else "", "sub": lines[2] if lines.size() > 2 else "", "hunt": true})
	_trauma(TRAUMA_BOSS)
	var session := HuntStatus.session_of(_ctx.run)
	var roar := session.boss_def.roar_cue if session != null and session.boss_def != null else &""
	play_cue(roar if roar != &"" else &"champion_roar", &"champion_roar")
	_hud.refresh_hunt(true)


# Pings every Hunt marker the map did not hold before (an Intel gain's circles, the lair) on the minimap.
func _ping_new_markers() -> void:
	var session := HuntStatus.session_of(_ctx.run)
	if session == null or session.hunt == null or session.hunt.markers == null:
		return
	for marker: MapMarker in session.hunt.markers.all():
		if not marker.hunt or _hunt_marks.has(marker.id):
			continue
		_hunt_marks[marker.id] = true
		if marker.kind != MapMarker.Kind.OUTLINE:
			_hud.sidebar().minimap().ping(marker.cell)


func _trauma(amount: float) -> void:
	if _ctx.world != null and is_instance_valid(_ctx.world) and _ctx.world.camera() != null:
		_ctx.world.camera().add_trauma(amount, Vector2.ZERO)


# Gate D: the warnings' `toll` at [param volume_db] (skipped without the cue).
func _toll(volume_db: float) -> void:
	if Audio.has_cue(&"toll"):
		Audio.play_at_volume(&"toll", volume_db)


## Plays [param cue] when the audio content has it, else [param fallback] when given and known (BE cues the audio
## content does not ship yet are skipped silently, never an error).
static func play_cue(cue: StringName, fallback: StringName = &"") -> void:
	if cue != &"" and Audio.has_cue(cue):
		Audio.play(cue)
	elif fallback != &"" and Audio.has_cue(fallback):
		Audio.play(fallback)
