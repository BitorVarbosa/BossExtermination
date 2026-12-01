class_name Sidebar
extends PanelContainer
## The permanent 240-px right column (GDD §15.2; DD UI_DESIGN 1.1, 3.3): rows H1-H15 keep their y at every canvas
## height, the log takes the rest and the command buttons anchor to the bottom, so it answers every question of the
## hunt and of a fight at a glance. Never covered by windows, toasts or banners. Its rows are the children of
## hud.tscn's %Sidebar/%Rows.
##
## Sidebar-local rects (GDD §15.2; BE phase C3: DD's header S1-S7 became the Hunt band and every DD row from HP down
## moved 16 px lower): the corruption bar H1 (8, 8, 224, 15); the boss tracker H2 (8, 28, 132, 34); the header H3-H5
## (8, 66, 132, 45); the minimap H6 (146, 28, 86, 86); the vitals H7-H10 (8, 120, 224, 52); the conditions H11 (8, 177,
## 224, 13); the hotbar H12-H13 (8, 196, 224, 86); the caption H14 or the cast panel (8, 286); the In-view list H15 at
## Yv = 305 (354 while aiming); the log H16 from Yl = Yv + (13 + 16n + 4 when n rows show) down to H − 42 (hidden below
## 21 px); the commands H17 at H − 36. A bare arena run (the engine's tests) has no hunt: H1 and H2 stay hidden.
##
## Hunt start (GDD §16.2 S13, §16.12): [method play_intro] slides the sidebar in from the right: its drawing's x offset
## follows a target tweened from +240 px to 0 over 1.2 s (QUINT out) on DH's 300 / 1 spring, clamped at rest, so it
## slams to a stop; Interface motion Calm slides it in 0.3 s, Off shows it at once. Only the drawing moves: its rect
## and every click target stay put from the first frame.

## The In-view list's y under the caption (GDD §15.2 H15).
const IN_VIEW_Y := 305
## The In-view list's y under the cast panel while aiming.
const IN_VIEW_Y_AIMING := 354
## The space between the In-view list and the log.
const LOG_GAP := 4
## The log's bottom margin (the command row's 36 px plus a 6-px gap).
const LOG_BOTTOM := 42
## Below this height the log hides.
const LOG_MIN_HEIGHT := 21
## The x of every row (the content column 8…232).
const ROW_X := 8
## The caption row's width (H14).
const CAPTION_WIDTH := 224
## The hotbar's y (H12) and the caption's (H14).
const HOTBAR_Y := 196
const CAPTION_Y := 286
## The Hunt band's rows (H1, H2).
const CORRUPTION_RECT := Rect2(8, 8, 224, 15)
const TRACKER_RECT := Rect2(8, 28, 132, 34)
## The slide-in (GDD §16.2 S13): the distance, the target's tween, the spring, the Calm slide.
const INTRO_DISTANCE := 240.0
const INTRO_SECONDS := 1.2
const INTRO_SPRING := Vector2(300.0, 1.0)
const INTRO_CALM_SECONDS := 0.3

var _ctx: WorldContext = null
var _aiming: bool = false
# The slide-in: its start (UiMotion.now(); -1 when none), the spring's offset and velocity, its fixed-step clock.
var _intro_started: float = -1.0
var _intro_x: float = 0.0
var _intro_v: float = 0.0
var _intro_clock: float = 0.0
var _intro_calm: bool = false

@onready var _rows: Control = $Rows
@onready var _corruption: CorruptionBar = $Rows/Corruption
@onready var _tracker: BossTracker = $Rows/BossTracker
@onready var _header: SidebarHeader = $Rows/Header
@onready var _minimap: Minimap = $Rows/Minimap
@onready var _vitals: PlayerVitals = $Rows/Vitals
@onready var _conditions: ConditionsRow = $Rows/Conditions
@onready var _hotbar: Hotbar = $Rows/Hotbar
@onready var _caption: Label = $Rows/Caption
@onready var _cast_panel: CastPanel = $Rows/CastPanel
@onready var _in_view: InViewList = $Rows/InView
@onready var _log: SidebarLog = $Rows/Log
@onready var _commands: CommandButtons = $Rows/Commands


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_caption.theme_type_variation = &"DimLabel"
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.clip_text = true
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_corruption.position = CORRUPTION_RECT.position
	_corruption.size = CORRUPTION_RECT.size
	_tracker.position = TRACKER_RECT.position
	_tracker.size = TRACKER_RECT.size
	_in_view.layout_changed.connect(layout_rows)
	resized.connect(layout_rows)
	set_process(false)
	layout_rows()


## Binds the rows.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	var session := HuntStatus.session_of(ctx.run) if ctx != null else null
	_corruption.visible = session != null
	if session != null:
		_corruption.set_boss(session.boss_def.id)
		HudHover.attach(_corruption, _corruption_tip)
	_tracker.bind(ctx)
	_header.bind(ctx)
	_minimap.bind(ctx)
	_vitals.bind(ctx)
	_conditions.bind(ctx)
	_hotbar.bind(ctx)
	_cast_panel.bind(ctx)
	_in_view.bind(ctx)
	_log.bind(ctx.messages if ctx != null else null)
	_commands.bind(ctx)
	refresh_clock()
	layout_rows()


## Refreshes every row from the run. BE phase D4: [param with_hotbar] false leaves the hotbar (the HUD refreshed it at
## the round's last batch end), [param with_hunt] false the Hunt band (the HUD's refresh_hunt does it once).
func refresh(with_hotbar: bool = true, with_hunt: bool = true) -> void:
	if _ctx == null or _ctx.run == null:
		return
	if with_hunt:
		refresh_clock()
		_tracker.refresh()
	_header.refresh()
	_minimap.refresh()
	if with_hotbar:
		_hotbar.refresh()
	_in_view.refresh()
	var hero := _ctx.run.player
	if hero != null and hero.conditions != null:
		_conditions.set_conditions(hero.conditions.instances())
	layout_rows()


## H1 from the hunt's clock at the turn the HUD shows ([param shown_turn]; -1 reads the session).
func refresh_clock(shown_turn: int = -1) -> void:
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null else null
	if session == null or session.clock == null:
		return
	var clock := session.clock
	var spent := session.turns_spent() if shown_turn < 0 else mini(shown_turn, clock.max_turns)
	_corruption.set_clock(spent, clock.max_turns, clock.stage_at(spent), clock.stages, _warning_at(clock, spent),
			clock.warnings)
	HudHover.refresh(_corruption)


## H14: the hovered or aimed slot's line ("2 · Charge · 3 Energy · CD 4 · range 1-4"); [param dim] for the empty hint.
func set_caption(caption_text: String, dim: bool = false) -> void:
	_caption.theme_type_variation = &"DimLabel" if dim else &"BodyLabel"
	_caption.uppercase = false
	_caption.text = caption_text


## H14 as a key-hint line in the micro font, upper case ("LOOK · TAB NEXT · V INFO · ENTER GO · ESC").
func set_caption_hint(hint_text: String) -> void:
	_caption.theme_type_variation = &"MicroLabel"
	_caption.uppercase = true
	_caption.text = hint_text


## The width of [param hint_text] in the key-hint caption's font (MicroLabel), so a hint can be chosen that fits the
## 224-px row instead of being cut by the ellipsis.
func hint_width(hint_text: String) -> float:
	var font := _caption.get_theme_font(&"font", &"MicroLabel")
	if font == null:
		return 0.0
	return font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_caption.get_theme_font_size(&"font_size", &"MicroLabel")).x


## The caption shown and its variation (tests).
func caption() -> Dictionary:
	return {"text": _caption.text, "variation": _caption.theme_type_variation}


## Aiming swaps the caption for the cast panel and moves the In-view list to y 354 (GDD §15.2 H14, H15).
func set_aiming(aiming: bool) -> void:
	_aiming = aiming
	_caption.visible = not aiming
	_cast_panel.visible = aiming and _cast_panel.visible
	if not aiming:
		_cast_panel.hide_panel()
	layout_rows()


## Recomputes Yv and Yl (the In-view list under the caption or the cast panel, the log in the space left).
func layout_rows() -> void:
	if _rows == null:
		return
	var height := size.y
	_hotbar.position.y = HOTBAR_Y
	_caption.position.y = CAPTION_Y
	_cast_panel.position.y = CAPTION_Y
	var yv := IN_VIEW_Y_AIMING if _aiming else IN_VIEW_Y
	var list := _in_view.list_height()
	_in_view.position = Vector2(ROW_X, yv)
	_in_view.size = Vector2(InViewList.LIST_WIDTH, maxi(list, InViewList.HEADER_HEIGHT))
	var yl := yv + (list + LOG_GAP if list > 0 else 0)
	var log_height := height - LOG_BOTTOM - yl
	_log.position = Vector2(ROW_X, yl)
	_log.size = Vector2(224, maxf(log_height, 0.0))
	_log.visible = log_height >= LOG_MIN_HEIGHT
	_log.set_tooltip_frame(get_global_rect() if is_inside_tree() else Rect2())
	_commands.position = Vector2(ROW_X, height - 36.0)
	_commands.size = Vector2(224, 28)


## GDD §16.2 S13: slides the sidebar in from the right (see the class notes). Returns whether it slides.
func play_intro() -> bool:
	var level := UiMotion.motion_level()
	if level == Settings.MOTION_OFF or not is_inside_tree():
		_end_intro()
		return false
	_intro_calm = level == Settings.MOTION_CALM
	_intro_started = UiMotion.now()
	_intro_x = INTRO_DISTANCE
	_intro_v = 0.0
	_intro_clock = 0.0
	UiMotion.set_visual_offset(self, Vector2(_intro_x, 0.0))
	set_process(true)
	return true


## Ends the slide-in at once (the sidebar in place).
func end_intro() -> void:
	_end_intro()


## Whether the slide-in plays (tests).
func is_intro_running() -> bool:
	return _intro_started >= 0.0


## The sidebar's drawn x offset now (tests: 240 at the start of the slide-in, 0 at rest).
func intro_offset() -> float:
	return UiMotion.visual_offset(self).x


func _process(delta: float) -> void:
	if _intro_started < 0.0:
		set_process(false)
		return
	var elapsed := UiMotion.now() - _intro_started
	if _intro_calm:
		var t := clampf(elapsed / INTRO_CALM_SECONDS, 0.0, 1.0)
		_intro_x = INTRO_DISTANCE * (1.0 - t) * (1.0 - t)
		if t >= 1.0:
			_end_intro()
			return
	else:
		# DH's spring at its fixed 1/60-s step chasing a target tweened QUINT out; clamped at rest (it never overshoots
		# to the left), so the slide slams to a stop.
		_intro_clock += minf(delta, 0.1)
		while _intro_clock >= UiSpring.DH_STEP:
			_intro_clock -= UiSpring.DH_STEP
			var t := clampf((UiMotion.now() - _intro_started) / INTRO_SECONDS, 0.0, 1.0)
			var target := INTRO_DISTANCE * pow(1.0 - t, 5.0)
			var accel := INTRO_SPRING.x * (target - _intro_x) - INTRO_SPRING.y * _intro_v
			_intro_v += accel * UiSpring.DH_STEP
			_intro_x += _intro_v * UiSpring.DH_STEP
			if _intro_x <= 0.0:
				_end_intro()
				return
		if elapsed >= INTRO_SECONDS + 1.0:
			_end_intro()
			return
	UiMotion.set_visual_offset(self, Vector2(roundf(_intro_x), 0.0))


func _end_intro() -> void:
	_intro_started = -1.0
	_intro_x = 0.0
	_intro_v = 0.0
	UiMotion.set_visual_offset(self, Vector2.ZERO)
	set_process(false)


func _warning_at(clock: CorruptionClock, spent: int) -> int:
	var level := 0
	for index in clock.warnings.size():
		if spent >= clock.warning_turn(index):
			level = index + 1
	return level


func _corruption_tip() -> TooltipContent:
	return HudTooltips.build(HudTooltips.ELEMENT_CORRUPTION, _ctx)


## The corruption bar H1.
func corruption() -> CorruptionBar:
	return _corruption


## The boss tracker H2.
func boss_tracker() -> BossTracker:
	return _tracker


## The header rows H3-H5.
func header() -> SidebarHeader:
	return _header


## The minimap H6.
func minimap() -> Minimap:
	return _minimap


## The bars H7-H10.
func vitals() -> PlayerVitals:
	return _vitals


## The conditions row H11.
func conditions() -> ConditionsRow:
	return _conditions


## The hotbar H12-H13.
func hotbar() -> Hotbar:
	return _hotbar


## The cast panel (H14 while aiming).
func cast_panel() -> CastPanel:
	return _cast_panel


## The In-view list H15.
func in_view() -> InViewList:
	return _in_view


## The log H16.
func log_view() -> SidebarLog:
	return _log


## The command buttons H17.
func commands() -> CommandButtons:
	return _commands
