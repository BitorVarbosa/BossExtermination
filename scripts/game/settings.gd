extends Node
## Per-device preferences (autoload Settings) in user://settings.cfg, kept apart from save.json because they belong
## to the machine, not to a profile (ARCHITECTURE §8): video, the UI scale DisplayScale reads (DECISIONS T3), the
## interface and gameplay options of the settings screen (UI_DESIGN 4.6), the audio volumes and the background mute
## the Audio service follows (UI_DESIGN 32.8; music and ambience since step 7), the rebindable controls as InputMap
## overrides (DECISIONS U1), the window offsets the UI remembers per device and per canvas size (DECISIONS U7,
## UI_DESIGN 4.7) and the one-time tips already shown (UI_DESIGN 4.21). Keys are [code]&"<section>/<name>"[/code]
## (ConfigFile section and key); a control override is [code]&"controls/<action>"[/code] holding an
## [code]Array[InputEvent][/code].
##
## The file is loaded and applied at startup. Values of known keys are converted to their default's type and clamped
## to their range, so a hand-edited file can never feed a consumer a wrong type. Control overrides are stored as plain
## dictionaries (never serialized objects, so a hand-edited file cannot instantiate anything), and the project
## bindings are snapshotted before the first override is applied, so any action can be restored. A damaged file falls
## back to the defaults (the damaged copy is kept as settings.cfg.corrupt).
##
## BE phase C5 (GDD §15.8): BE's keys are added (Creature plates, Quest tracker, Auto-pickup, Confirm long rests) and DD's
## Light and Confirm descending are retired ([constant RETIRED]: no row; their readers still get a value).

## Emitted after a stored value changed: [method set_value] emits its key (control keys included),
## [method set_window_position] [code]&"windows/<key>"[/code], [method mark_tip_shown] [code]&"tips/<id>"[/code];
## the resets emit [code]&"controls"[/code], [code]&"windows"[/code] and [code]&"tips"[/code].
signal changed(key: StringName)

## Proposed: the settings file (ARCHITECTURE §8).
const FILE_PATH := "user://settings.cfg"

## Proposed: int key, default [constant WINDOW_MAXIMIZED]: the window mode (UI_DESIGN 4.6; replaces the scaffold's
## video/fullscreen). Applied at startup only when stored, so a command-line window size is kept otherwise.
const WINDOW_MODE := &"video/window_mode"
## Proposed: int key, default 0: the UI scale factor; 0 lets DisplayScale pick it from the window size (DECISIONS T3).
const UI_SCALE := &"video/ui_scale"
## Proposed: bool key, default true: vertical sync.
const VSYNC := &"video/vsync"
## Proposed: int key, default 60: the frame-rate cap (60, 120, 144, or [constant MAX_FPS_UNLIMITED]).
const MAX_FPS := &"video/max_fps"
## Proposed: float key, default [constant TOOLTIP_NORMAL]: seconds before a tooltip shows (UI_DESIGN 5.2).
const TOOLTIP_DELAY := &"interface/tooltip_delay"
## Proposed: bool key, default true: one-time tips (UI_DESIGN 4.21).
const SHOW_TIPS := &"interface/show_tips"
## Proposed: bool key, default true: the cursor hint chip (UI_DESIGN 12.2).
const CURSOR_HINTS := &"interface/cursor_hints"
## Proposed: bool key, default true: the travel path preview on hover (UI_DESIGN 3.7).
const PATH_PREVIEW := &"interface/path_preview"
## Proposed: int key, default [constant ENEMY_BARS_DAMAGED]: when enemy health bars show.
const ENEMY_BARS := &"interface/enemy_bars"
## Proposed: bool key, default true: floating damage and heal numbers.
const DAMAGE_NUMBERS := &"gameplay/damage_numbers"
## Proposed: bool key, default true: the threat chips and ghosts (UI_DESIGN 6.11).
const THREAT_PREVIEW := &"interface/threat_preview"
## Proposed: bool key, default false: movement highlights around the hero (UI_DESIGN 3.7).
const MOVE_HIGHLIGHTS := &"interface/move_highlights"
## Proposed: bool key, default false: draw the cell grid over the floor.
const SHOW_GRID := &"gameplay/show_grid"
## Changed (milestone 20 step 3, DECISIONS JU8): int key, default [constant SCREEN_SHAKE_FULL]: the camera's trauma
## shake, Off, Gentle or Full (UI_DESIGN 32.8). It replaces the bool interface/screen_kick, migrated on load
## ([constant LEGACY_SCREEN_KICK]: on becomes Full, off becomes Off).
const SCREEN_SHAKE := &"interface/screen_shake"
## Addition (milestone 20 step 3): the key Screen shake replaced, read once by the migration in [method load_settings].
const LEGACY_SCREEN_KICK := &"interface/screen_kick"
## Addition (milestone 20 step 3, DECISIONS JU7): bool key, default true: the replay's hit-stop.
const HIT_PAUSE := &"gameplay/hit_pause"
## Addition (milestone 20 step 4, DECISIONS JU10): int key, default [constant PARTICLES_FULL]: the world's particles
## and the flights to the HUD, Off, Reduced or Full (UI_DESIGN 32.8; PixelBurst.set_amount).
const PARTICLES := &"interface/particles"
## Addition (milestone 20 step 5, DECISIONS JU17 as amended): int key, the dungeon's torchlight (WorldLight). BE phase C5:
## retired (GDD §15.8 "Dropped DD keys": no light pass in v1): no row and no default of its own; [method get_value]
## answers [constant RETIRED]'s [constant LIGHT_FULL] for the code that still reads it (WorldLight, its tests).
const LIGHT := &"interface/light"
## Addition (milestone 21 step 1, DECISIONS MJ11): int key, default [constant MOTION_FULL]: Interface motion, the UI's
## motion (windows, dialogs, screens, tabs, toasts, the drag's lift, the springs and the cascades), Off, Calm or Full
## (UI_DESIGN 33.9; UiSpring, UiMotion). The world's motion stays under Animation speed.
const MOTION := &"interface/motion"
## Addition (milestone 21 step 4, DECISIONS MJ5, MJ11): int key, default [constant BLOOD_FULL]: the blood a hit throws
## and leaves, Off, Light (milestone 20's: droplets at the feet, a splatter per corpse) or Full (UI_DESIGN 33.5, 33.9;
## WorldView.blood_level).
const BLOOD := &"interface/blood"
## Proposed: bool key, default false: no white hit flashes and static pulses.
const REDUCE_FLASHING := &"interface/reduce_flashing"
## Proposed: bool key, default false: rarity pips on item slots.
const RARITY_PIPS := &"interface/rarity_pips"
## Proposed: bool key, default true: keep the hero visible beside docked windows (UI_DESIGN 3.8).
const FRAME_HERO := &"interface/frame_hero"
## Proposed: float key, default [constant ANIMATION_NORMAL]: the replay speed multiplier, [constant ANIMATION_INSTANT]
## for Instant (UI_DESIGN 4.6, 8.2; replaces the scaffold's gameplay/fast_replay).
const ANIMATION_SPEED := &"gameplay/animation_speed"
## Proposed: bool key, default true: hold-to-walk stops when a hostile appears or the hero is hurt.
const WALK_STOPS := &"gameplay/walk_stops"
## Proposed: bool key, default true: travel stops when an item comes into view (UI_DESIGN 6.9).
const TRAVEL_ITEM_STOP := &"gameplay/travel_item_stop"
## Proposed: bool key, default false: click-to-travel waits for a confirming click on the previewed path.
const TRAVEL_CONFIRM := &"gameplay/travel_confirm"
## Proposed: int key: when the descend prompt shows (G6: never off). BE phase C5: retired (GDD §15.8 "Dropped DD keys":
## no floors): no row; [method get_value] answers [constant RETIRED]'s [constant CONFIRM_DESCEND_LOOT].
const CONFIRM_DESCEND := &"gameplay/confirm_descend"
## BE phase C5 (GDD §15.8, §17.3, §20 Q33): int key, default [constant PLATES_ON]: the creatures' plates, On, Threats
## only or Off (the world view reads it).
const CREATURE_PLATES := &"interface/creature_plates"
## BE phase C5 (GDD §15.3, §15.8): bool key, default true: the map area's objective tracker (the HUD reads it).
const QUEST_TRACKER := &"interface/quest_tracker"
## BE phase C5 (GDD §9.14, §15.8): int key, default [constant AUTO_PICKUP_ALL]: what a step onto a pile picks up, All,
## Skip Common gear or Off (the move action reads it, integration §4's open request).
const AUTO_PICKUP := &"gameplay/auto_pickup"
## BE phase C5 (GDD §4.6, §15.8): bool key, default true: a rest of more than 30 turns asks first.
const CONFIRM_LONG_RESTS := &"gameplay/confirm_long_rests"
## Proposed: bool key, default true: dropping a Rare or better item asks first.
const CONFIRM_DROP_RARE := &"gameplay/confirm_drop_rare"
## Proposed: bool key, default true: the aimed skill's key again casts (DECISIONS U5).
const QUICK_CAST := &"gameplay/quick_cast"
## Addition (milestone 20, UI_DESIGN 32.8): int key, default 80: the Master volume in percent (0-100, steps of 10).
const AUDIO_MASTER := &"audio/master"
## Addition (milestone 20): int key, default 70 (100 until step 8's tuning: a busy fight sat 12 to 15 dB over the
## music; UI_DESIGN 32.8): the Effects volume in percent.
const AUDIO_EFFECTS := &"audio/effects"
## Addition (milestone 20): int key, default 50 (70 until step 8's tuning, which kept it 3 dB under the effects): the
## Interface volume in percent.
const AUDIO_INTERFACE := &"audio/interface"
## Addition (milestone 20 step 7, UI_DESIGN 32.8): int key, default 80 (60 until step 8's tuning): the Music volume in
## percent (the tracks and the jingles; 0 plays no music at all).
const AUDIO_MUSIC := &"audio/music"
## Addition (milestone 20 step 7): int key, default 70: the Ambience volume in percent (the dungeon's loops).
const AUDIO_AMBIENCE := &"audio/ambience"
## Addition (milestone 20): bool key, default true: the game falls silent while its window is in the background.
const AUDIO_MUTE_BACKGROUND := &"audio/mute_background"
## Proposed: the ConfigFile section of the InputMap overrides (one key per action name).
const CONTROLS_SECTION := "controls"
## Proposed: the ConfigFile section of the remembered window offsets (one key per [method window_key]).
const WINDOWS_SECTION := "windows"
## Proposed: the ConfigFile section of the one-time tips already shown (one key per tip id).
const TIPS_SECTION := "tips"

## Proposed: [constant WINDOW_MODE] value: the maximised window (the project's default).
const WINDOW_MAXIMIZED := 0
## Proposed: [constant WINDOW_MODE] value: a normal window.
const WINDOW_WINDOWED := 1
## Proposed: [constant WINDOW_MODE] value: borderless fullscreen.
const WINDOW_FULLSCREEN := 2
## Proposed: [constant WINDOW_MODE] value: exclusive fullscreen.
const WINDOW_EXCLUSIVE := 3
## Proposed: [constant MAX_FPS] value: no frame-rate cap.
const MAX_FPS_UNLIMITED := 0
## Proposed: [constant TOOLTIP_DELAY] value: Normal, 0.40 s.
const TOOLTIP_NORMAL := 0.4
## Proposed: [constant TOOLTIP_DELAY] value: Short, 0.20 s.
const TOOLTIP_SHORT := 0.2
## Proposed: [constant TOOLTIP_DELAY] value: Long, 0.80 s.
const TOOLTIP_LONG := 0.8
## Proposed: [constant ENEMY_BARS] value: an enemy's bar shows once it is damaged (always while aiming).
const ENEMY_BARS_DAMAGED := 0
## Proposed: [constant ENEMY_BARS] value: enemy bars always show.
const ENEMY_BARS_ALWAYS := 1
## Proposed: [constant ANIMATION_SPEED] value: Normal (×1).
const ANIMATION_NORMAL := 1.0
## Proposed: [constant ANIMATION_SPEED] value: Fast (×1.5).
const ANIMATION_FAST := 1.5
## Proposed: [constant ANIMATION_SPEED] value: Instant (each batch jumps to its end state; numbers and log lines stay).
const ANIMATION_INSTANT := 0.0
## Addition: [constant SCREEN_SHAKE] value: no shake.
const SCREEN_SHAKE_OFF := 0
## Addition: [constant SCREEN_SHAKE] value: half the offsets.
const SCREEN_SHAKE_GENTLE := 1
## Addition: [constant SCREEN_SHAKE] value: the full offsets.
const SCREEN_SHAKE_FULL := 2
## Addition (milestone 20 step 4): [constant PARTICLES] value: no particles (deaths still dissolve; values show at once).
const PARTICLES_OFF := 0
## Addition: [constant PARTICLES] value: half the counts, no ambient motes.
const PARTICLES_REDUCED := 1
## Addition: [constant PARTICLES] value: every particle.
const PARTICLES_FULL := 2
## Addition (milestone 20 step 5): [constant LIGHT] value: no light pass (the map as before; no edge shade).
const LIGHT_OFF := 0
## Addition: [constant LIGHT] value: the lights' warmth only; nothing in view is darkened.
const LIGHT_SOFT := 1
## Addition: [constant LIGHT] value: the torchlight (the view darkens away from the lights).
const LIGHT_FULL := 2
## Addition (milestone 21 step 1): [constant MOTION] value: no offsets at all; things fade in place.
const MOTION_OFF := 0
## Addition: [constant MOTION] value: springs at ζ = 1 (no overshoot) with half their kicks, and no stagger.
const MOTION_CALM := 1
## Addition: [constant MOTION] value: every motion as designed.
const MOTION_FULL := 2
## Addition (milestone 21 step 4): [constant BLOOD] value: no red or green blood, ichor or pool (globs, bone chips and
## sparks stay as particles and leave nothing).
const BLOOD_OFF := 0
## Addition: [constant BLOOD] value: milestone 20's blood exactly.
const BLOOD_LIGHT := 1
## Addition: [constant BLOOD] value: more and farther droplets by the damage, lasting dots, splatters, splashes and
## spreading pools.
const BLOOD_FULL := 2
## Proposed: [constant CONFIRM_DESCEND] value: the descend prompt shows when loot the player has seen remains.
const CONFIRM_DESCEND_LOOT := 0
## Proposed: [constant CONFIRM_DESCEND] value: the descend prompt always shows.
const CONFIRM_DESCEND_ALWAYS := 1
## BE phase C5: [constant CREATURE_PLATES] values: no plates, only the threats' plates, every creature's plate.
const PLATES_OFF := 0
const PLATES_THREATS := 1
const PLATES_ON := 2
## BE phase C5: [constant AUTO_PICKUP] values: nothing, everything but Common gear, everything.
const AUTO_PICKUP_OFF := 0
const AUTO_PICKUP_SKIP_COMMON := 1
const AUTO_PICKUP_ALL := 2

## Proposed: the default of every key above ([method get_value] falls back to it).
const DEFAULTS := {
	WINDOW_MODE: WINDOW_MAXIMIZED,
	UI_SCALE: 0,
	VSYNC: true,
	MAX_FPS: 60,
	TOOLTIP_DELAY: TOOLTIP_NORMAL,
	SHOW_TIPS: true,
	CURSOR_HINTS: true,
	PATH_PREVIEW: true,
	ENEMY_BARS: ENEMY_BARS_DAMAGED,
	DAMAGE_NUMBERS: true,
	THREAT_PREVIEW: true,
	MOVE_HIGHLIGHTS: false,
	SHOW_GRID: false,
	SCREEN_SHAKE: SCREEN_SHAKE_FULL,
	REDUCE_FLASHING: false,
	RARITY_PIPS: false,
	FRAME_HERO: true,
	ANIMATION_SPEED: ANIMATION_NORMAL,
	WALK_STOPS: true,
	TRAVEL_ITEM_STOP: true,
	TRAVEL_CONFIRM: false,
	CONFIRM_DROP_RARE: true,
	AUTO_PICKUP: AUTO_PICKUP_ALL,
	CONFIRM_LONG_RESTS: true,
	CREATURE_PLATES: PLATES_ON,
	QUEST_TRACKER: true,
	QUICK_CAST: true,
	HIT_PAUSE: true,
	PARTICLES: PARTICLES_FULL,
	MOTION: MOTION_FULL,
	BLOOD: BLOOD_FULL,
	AUDIO_MASTER: 80,
	AUDIO_EFFECTS: 70,
	AUDIO_INTERFACE: 50,
	AUDIO_MUSIC: 80,
	AUDIO_AMBIENCE: 70,
	AUDIO_MUTE_BACKGROUND: true,
}
## BE phase C5 (GDD §15.8 "Dropped DD keys"): the retired keys' values, answered by [method get_value] (stored or not)
## for the code that still reads them; they have no row and are not in [constant DEFAULTS].
const RETIRED := {
	LIGHT: LIGHT_FULL,
	CONFIRM_DESCEND: CONFIRM_DESCEND_LOOT,
}
## Proposed: the largest UI scale factor the setting accepts.
const MAX_UI_SCALE := 8
## Proposed: the range numeric keys are clamped to, as [code]Vector2(min, max)[/code].
const LIMITS := {
	WINDOW_MODE: Vector2(WINDOW_MAXIMIZED, WINDOW_EXCLUSIVE),
	UI_SCALE: Vector2(0, MAX_UI_SCALE),
	MAX_FPS: Vector2(0, 1000),
	TOOLTIP_DELAY: Vector2(0.0, 5.0),
	ENEMY_BARS: Vector2(ENEMY_BARS_DAMAGED, ENEMY_BARS_ALWAYS),
	ANIMATION_SPEED: Vector2(ANIMATION_INSTANT, 4.0),
	SCREEN_SHAKE: Vector2(SCREEN_SHAKE_OFF, SCREEN_SHAKE_FULL),
	PARTICLES: Vector2(PARTICLES_OFF, PARTICLES_FULL),
	CREATURE_PLATES: Vector2(PLATES_OFF, PLATES_ON),
	AUTO_PICKUP: Vector2(AUTO_PICKUP_OFF, AUTO_PICKUP_ALL),
	MOTION: Vector2(MOTION_OFF, MOTION_FULL),
	BLOOD: Vector2(BLOOD_OFF, BLOOD_FULL),
	AUDIO_MASTER: Vector2(0, 100),
	AUDIO_EFFECTS: Vector2(0, 100),
	AUDIO_INTERFACE: Vector2(0, 100),
	AUDIO_MUSIC: Vector2(0, 100),
	AUDIO_AMBIENCE: Vector2(0, 100),
}

## Proposed: the file this instance reads and writes ([constant FILE_PATH]; tests point a separate instance
## elsewhere).
var file_path: String = FILE_PATH

var _config := ConfigFile.new()
## Project bindings of every action, taken before the first override is applied: {StringName: Array[InputEvent]}.
var _project_events: Dictionary = {}


func _ready() -> void:
	load_settings()
	apply_video()
	apply_controls()


## Proposed: (re)reads [member file_path]; a missing file means the defaults, a damaged one is kept as
## [code]<file>.corrupt[/code] and replaced by the defaults. Older keys are migrated and the file rewritten once
## (milestone 20: Screen kick becomes Screen shake).
func load_settings() -> void:
	_config = ConfigFile.new()
	if not FileAccess.file_exists(file_path):
		return
	var error := _config.load(file_path)
	if error != OK:
		push_warning("Settings: %s could not be read (%s); the defaults are used." % [file_path, error_string(error)])
		_config = ConfigFile.new()
		DirAccess.rename_absolute(file_path, file_path + ".corrupt")
		return
	_migrate()


# Milestone 20 step 3 (DECISIONS JU8): the bool interface/screen_kick becomes interface/screen_shake, on as Full and
# off as Off (a value that is not a bool reads as on, its old default); a Screen shake already stored wins. The old
# key is dropped and the file rewritten.
func _migrate() -> void:
	var legacy := _split(LEGACY_SCREEN_KICK)
	if not _config.has_section_key(legacy[0], legacy[1]):
		return
	var kick: Variant = _config.get_value(legacy[0], legacy[1])
	_config.erase_section_key(legacy[0], legacy[1])
	var shake := _split(SCREEN_SHAKE)
	if not _config.has_section_key(shake[0], shake[1]):
		var off := kick is bool and not bool(kick)
		_config.set_value(shake[0], shake[1], SCREEN_SHAKE_OFF if off else SCREEN_SHAKE_FULL)
	_save()


## The value stored for [param key], else its default from [constant DEFAULTS] (null for a key without one). A
## stored value of the wrong type reads as the default; a number outside its [constant LIMITS] range is clamped. For a
## control key, the stored override ([code]Array[InputEvent][/code]) or null.
func get_value(key: StringName) -> Variant:
	var parts := _split(key)
	if parts.is_empty():
		return null
	if parts[0] == CONTROLS_SECTION:
		return _override_events(parts[1])
	var fallback: Variant = DEFAULTS.get(key, RETIRED.get(key))
	if not _config.has_section_key(parts[0], parts[1]):
		return fallback
	var value: Variant = _config.get_value(parts[0], parts[1])
	if fallback == null:
		return value
	var coerced: Variant = _coerce(value, fallback)
	return fallback if coerced == null else _clamped(key, coerced)


## Stores [param value] under [param key] (null removes the stored value, so the default applies again), writes
## [member file_path], applies video and control keys at once and emits [signal changed]. A value of a known key is
## converted to the default's type and clamped to its [constant LIMITS] range (a value that cannot be converted is
## refused); an unchanged value writes nothing. For a control key, [param value] is the action's new events (an Array
## of InputEvent), or null to restore the project binding.
func set_value(key: StringName, value: Variant) -> void:
	var parts := _split(key)
	if parts.is_empty():
		push_warning("Settings: '%s' is not a <section>/<name> key." % key)
		return
	if parts[0] == CONTROLS_SECTION:
		_set_control(StringName(parts[1]), value)
		return
	var stored: Variant = value
	var fallback: Variant = DEFAULTS.get(key, RETIRED.get(key))
	if stored != null and fallback != null:
		stored = _coerce(stored, fallback)
		if stored == null:
			push_warning("Settings: %s expects a %s value." % [key, type_string(typeof(fallback))])
			return
		stored = _clamped(key, stored)
	if _config.has_section_key(parts[0], parts[1]):
		if stored != null and _same_value(_config.get_value(parts[0], parts[1]), stored):
			return
	elif stored == null:
		return
	if stored == null:
		_config.erase_section_key(parts[0], parts[1])
	else:
		_config.set_value(parts[0], parts[1], stored)
	_save()
	if parts[0] == "video":
		apply_video()
		if key == WINDOW_MODE and stored == null:
			_apply_window_mode(int(DEFAULTS[WINDOW_MODE]))
	changed.emit(key)


## Proposed: applies the video keys to the window: the window mode (only when one is stored, so a window size given
## on the command line is kept by default), vsync and the frame-rate cap; nothing in a headless run.
func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _config.has_section_key("video", "window_mode"):
		_apply_window_mode(int(get_value(WINDOW_MODE)))
	var vsync := DisplayServer.VSYNC_ENABLED if bool(get_value(VSYNC)) else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != vsync:
		DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = int(get_value(MAX_FPS))


## Applies the stored control overrides to the InputMap; actions without an override keep the project bindings.
## Overrides of actions the project does not define (any more) stay stored but are ignored.
func apply_controls() -> void:
	_snapshot_project_events()
	if not _config.has_section(CONTROLS_SECTION):
		return
	for action_name: String in _config.get_section_keys(CONTROLS_SECTION):
		var action := StringName(action_name)
		if not InputMap.has_action(action):
			continue
		var events: Variant = _override_events(action_name)
		if events is Array:
			_set_action_events(action, events)


## Proposed: removes every control override and restores the project bindings (the settings screen's reset).
func reset_controls() -> void:
	_snapshot_project_events()
	if _config.has_section(CONTROLS_SECTION):
		_config.erase_section(CONTROLS_SECTION)
		_save()
	for action: StringName in _project_events:
		if InputMap.has_action(action):
			_set_action_events(action, _project_events[action])
	changed.emit(&"controls")


## Proposed: the project binding of [param action] (its events before any override), for the settings screen's
## per-action reset and "default" labels; empty for an unknown action.
func default_events(action: StringName) -> Array[InputEvent]:
	_snapshot_project_events()
	var events: Array[InputEvent] = []
	if _project_events.has(action):
		events.assign(_project_events[action])
	return events


## Proposed: the per-device key of a window offset for a canvas of [param canvas] logical pixels:
## [code]<window_id>@<W>x<H>[/code] (UI_DESIGN 4.7: offsets are remembered per canvas-size bucket), for
## [method window_position] and [method set_window_position].
static func window_key(window_id: StringName, canvas: Vector2i) -> StringName:
	return StringName("%s@%dx%d" % [window_id, canvas.x, canvas.y])


## Proposed: the remembered position of the window [param window_id] (usually a [method window_key]) on this device,
## or [param fallback].
func window_position(window_id: StringName, fallback: Vector2) -> Vector2:
	if not _config.has_section_key(WINDOWS_SECTION, String(window_id)):
		return fallback
	var value: Variant = _config.get_value(WINDOWS_SECTION, String(window_id))
	if value is Vector2 or value is Vector2i:
		return Vector2(value)
	return fallback


## Proposed: remembers the position of the window [param window_id] (usually a [method window_key]) on this device
## (written to the settings file).
func set_window_position(window_id: StringName, pos: Vector2) -> void:
	var key := String(window_id)
	if _config.has_section_key(WINDOWS_SECTION, key):
		var current: Variant = _config.get_value(WINDOWS_SECTION, key)
		if current is Vector2 and (current as Vector2).is_equal_approx(pos):
			return
	_config.set_value(WINDOWS_SECTION, key, pos)
	_save()
	changed.emit(StringName("%s/%s" % [WINDOWS_SECTION, key]))


## Proposed: forgets every remembered window offset (Settings, Interface, Window layout: Reset positions).
func reset_window_positions() -> void:
	if not _config.has_section(WINDOWS_SECTION):
		return
	_config.erase_section(WINDOWS_SECTION)
	_save()
	changed.emit(StringName(WINDOWS_SECTION))


## Proposed: whether the one-time tip [param tip_id] was already shown on this device (UI_DESIGN 4.21).
func tip_shown(tip_id: StringName) -> bool:
	return _config.has_section_key(TIPS_SECTION, String(tip_id))


## Proposed: records that the tip [param tip_id] was shown, so it never shows again on this device.
func mark_tip_shown(tip_id: StringName) -> void:
	if String(tip_id).is_empty() or tip_shown(tip_id):
		return
	_config.set_value(TIPS_SECTION, String(tip_id), true)
	_save()
	changed.emit(StringName("%s/%s" % [TIPS_SECTION, tip_id]))


## Proposed: forgets the tips already shown (Settings, Interface: Reset tips), so they show again.
func reset_tips() -> void:
	if not _config.has_section(TIPS_SECTION):
		return
	_config.erase_section(TIPS_SECTION)
	_save()
	changed.emit(StringName(TIPS_SECTION))


# --- Video ---------------------------------------------------------------------------------------------------------


## Puts the window in the [constant WINDOW_MODE] value [param mode] (nothing in a headless run). After startup the
## change goes through DisplayScale.change_window_mode, so it never shrinks the UI (DECISIONS T3). At startup that
## autoload is already in the tree but not ready (autoloads enter the tree before any _ready runs): the mode is set
## directly, and DisplayScale fits a normal window itself in its _ready.
func _apply_window_mode(mode: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target := DisplayServer.WINDOW_MODE_MAXIMIZED
	match mode:
		WINDOW_WINDOWED:
			target = DisplayServer.WINDOW_MODE_WINDOWED
		WINDOW_FULLSCREEN:
			target = DisplayServer.WINDOW_MODE_FULLSCREEN
		WINDOW_EXCLUSIVE:
			target = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if DisplayServer.window_get_mode() == target:
		return
	if DisplayScale.is_node_ready():
		DisplayScale.change_window_mode(target)
	else:
		DisplayServer.window_set_mode(target)


# --- Controls ------------------------------------------------------------------------------------------------------


func _set_control(action: StringName, value: Variant) -> void:
	_snapshot_project_events()
	var key := StringName("%s/%s" % [CONTROLS_SECTION, action])
	if value == null:
		if not _config.has_section_key(CONTROLS_SECTION, String(action)):
			return
		_config.erase_section_key(CONTROLS_SECTION, String(action))
		_save()
		if InputMap.has_action(action) and _project_events.has(action):
			_set_action_events(action, _project_events[action])
		changed.emit(key)
		return
	if not (value is Array):
		push_warning("Settings: %s expects an Array of InputEvent." % key)
		return
	var events: Array[InputEvent] = []
	var records: Array = []
	for item: Variant in (value as Array):
		if item is InputEvent:
			var record := _event_to_dict(item)
			if not record.is_empty():
				events.append(item)
				records.append(record)
	if _config.has_section_key(CONTROLS_SECTION, String(action)) \
			and _config.get_value(CONTROLS_SECTION, String(action)) == records:
		return
	_config.set_value(CONTROLS_SECTION, String(action), records)
	_save()
	if InputMap.has_action(action):
		_set_action_events(action, events)
	changed.emit(key)


func _override_events(action_name: String) -> Variant:
	if not _config.has_section_key(CONTROLS_SECTION, action_name):
		return null
	var stored: Variant = _config.get_value(CONTROLS_SECTION, action_name)
	var events: Array[InputEvent] = []
	if stored is Array:
		for record: Variant in (stored as Array):
			if record is Dictionary:
				var event := _event_from_dict(record)
				if event != null:
					events.append(event)
	return events


func _set_action_events(action: StringName, events: Array) -> void:
	InputMap.action_erase_events(action)
	for event: Variant in events:
		if event is InputEvent:
			InputMap.action_add_event(action, event)


func _snapshot_project_events() -> void:
	for action: StringName in InputMap.get_actions():
		if not _project_events.has(action):
			_project_events[action] = InputMap.action_get_events(action).duplicate()


## A plain record of a key, mouse button or joypad event ({} for other event types).
func _event_to_dict(event: InputEvent) -> Dictionary:
	var record := {}
	if event is InputEventKey:
		var key_event := event as InputEventKey
		record = {"type": "key", "keycode": key_event.keycode, "physical_keycode": key_event.physical_keycode,
				"key_label": key_event.key_label, "location": key_event.location}
	elif event is InputEventMouseButton:
		record = {"type": "mouse_button", "button_index": (event as InputEventMouseButton).button_index}
	elif event is InputEventJoypadButton:
		record = {"type": "joypad_button", "button_index": (event as InputEventJoypadButton).button_index}
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		record = {"type": "joypad_motion", "axis": motion.axis, "axis_value": signf(motion.axis_value)}
	else:
		return {}
	if event is InputEventWithModifiers:
		var mods := event as InputEventWithModifiers
		record["shift"] = mods.shift_pressed
		record["ctrl"] = mods.ctrl_pressed
		record["alt"] = mods.alt_pressed
		record["meta"] = mods.meta_pressed
		record["command_or_control"] = mods.command_or_control_autoremap
	record["device"] = event.device
	return record


## The event a [method _event_to_dict] record describes, or null when the record is invalid.
func _event_from_dict(record: Dictionary) -> InputEvent:
	var event: InputEvent = null
	match str(record.get("type", "")):
		"key":
			var key_event := InputEventKey.new()
			key_event.keycode = _int(record, "keycode") as Key
			key_event.physical_keycode = _int(record, "physical_keycode") as Key
			key_event.key_label = _int(record, "key_label") as Key
			key_event.location = _int(record, "location") as KeyLocation
			if key_event.keycode == KEY_NONE and key_event.physical_keycode == KEY_NONE \
					and key_event.key_label == KEY_NONE:
				return null
			event = key_event
		"mouse_button":
			var button := InputEventMouseButton.new()
			button.button_index = _int(record, "button_index") as MouseButton
			if button.button_index == MOUSE_BUTTON_NONE:
				return null
			event = button
		"joypad_button":
			var joy_button := InputEventJoypadButton.new()
			joy_button.button_index = _int(record, "button_index") as JoyButton
			event = joy_button
		"joypad_motion":
			var motion := InputEventJoypadMotion.new()
			motion.axis = _int(record, "axis") as JoyAxis
			motion.axis_value = -1.0 if float(record.get("axis_value", 1.0)) < 0.0 else 1.0
			event = motion
		_:
			return null
	if event is InputEventWithModifiers:
		var mods := event as InputEventWithModifiers
		mods.command_or_control_autoremap = bool(record.get("command_or_control", false))
		if not mods.command_or_control_autoremap:
			mods.ctrl_pressed = bool(record.get("ctrl", false))
			mods.meta_pressed = bool(record.get("meta", false))
		mods.shift_pressed = bool(record.get("shift", false))
		mods.alt_pressed = bool(record.get("alt", false))
	event.device = _int(record, "device", -1)
	return event


# --- Helpers -------------------------------------------------------------------------------------------------------


func _save() -> void:
	var error := _config.save(file_path)
	if error != OK:
		push_warning("Settings: %s could not be written (%s)." % [file_path, error_string(error)])


## [section, name] of a [code]"section/name"[/code] key, or [] when it has no section.
func _split(key: StringName) -> PackedStringArray:
	var text := String(key)
	var slash := text.find("/")
	if slash <= 0 or slash == text.length() - 1:
		return PackedStringArray()
	return PackedStringArray([text.left(slash), text.substr(slash + 1)])


## [param value] converted to the type of [param fallback] (bool, int or float), or null when it cannot be.
func _coerce(value: Variant, fallback: Variant) -> Variant:
	match typeof(fallback):
		TYPE_BOOL:
			if value is bool:
				return value
		TYPE_INT:
			if value is int:
				return value
			if value is float and is_finite(value):
				return int(value)
		TYPE_FLOAT:
			if (value is float and is_finite(value)) or value is int:
				return float(value)
		_:
			if typeof(value) == typeof(fallback):
				return value
	return null


## [param value] (already of its default's type) clamped to the [constant LIMITS] range of [param key].
func _clamped(key: StringName, value: Variant) -> Variant:
	if not LIMITS.has(key):
		return value
	var span: Vector2 = LIMITS[key]
	if value is int:
		return clampi(int(value), int(span.x), int(span.y))
	if value is float:
		return clampf(float(value), span.x, span.y)
	return value


func _same_value(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


func _int(record: Dictionary, key: String, fallback: int = 0) -> int:
	var value: Variant = record.get(key, fallback)
	if value is int:
		return value
	if value is float and is_finite(value):
		return int(value)
	return fallback
