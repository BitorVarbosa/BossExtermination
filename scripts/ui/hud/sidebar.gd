class_name Sidebar
extends PanelContainer
## The permanent 240-px right column (UI_DESIGN 1.1, 3.3, 3.10): rows S1-S16 keep their y at every canvas height, the
## log takes the rest and the command buttons anchor to the bottom, so it answers every combat question at a glance.
## Never covered by windows, toasts or banners. Its rows are the children of hud.tscn's %Sidebar/%Rows.
##
## Sidebar-local rects (3.3): header S1-S6 (8, 8, 132, 90), minimap S7 (146, 8, 86, 86), vitals S8-S11 (8, 104, 224,
## 52), conditions S12 (8, 161, 224, 13), hotbar S13-S14 (8, 180, 224, 86), caption S15 or cast panel S15' (8, 270),
## In-view S16 at Yv = 289 (338 while aiming), the log S17 from Yl = Yv + (13 + 16n + 4 when n rows show) down to
## H - 42 (hidden below 21 px), and the commands S18 at H - 36.

## Proposed addition: The In-view list's y under the caption (3.3 S16).
const IN_VIEW_Y := 289
## Proposed addition: The In-view list's y under the cast panel while aiming.
const IN_VIEW_Y_AIMING := 338
## Proposed addition: The space between the In-view list and the log.
const LOG_GAP := 4
## Proposed addition: The log's bottom margin (the command row's 36 px plus a 6-px gap).
const LOG_BOTTOM := 42
## Proposed addition: Below this height the log hides.
const LOG_MIN_HEIGHT := 21
## Proposed addition: The x of every row (the content column 8…232).
const ROW_X := 8
## Proposed addition: The caption row's width (S15).
const CAPTION_WIDTH := 224
## Proposed addition (UI_DESIGN 13.9): the party block's y (between the conditions row and the hotbar).
const PARTY_Y := 178
## Proposed addition: the hotbar's y (S13) and the caption's (S15) without a party block.
const HOTBAR_Y := 180
const CAPTION_Y := 270
## Proposed addition: below this sidebar height the party block is one row of cells (UI_DESIGN 13.9 compact).
const COMPACT_HEIGHT := 500.0

var _ctx: DungeonContext = null
var _aiming: bool = false
var _party: PartyFrames = null

@onready var _rows: Control = $Rows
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
	_party = PartyFrames.new()
	_party.name = "Party"
	_party.position = Vector2(ROW_X, PARTY_Y)
	_rows.add_child(_party)
	_caption.theme_type_variation = &"DimLabel"
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.clip_text = true
	_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_in_view.layout_changed.connect(layout_rows)
	resized.connect(layout_rows)
	layout_rows()


## Proposed: Binds the rows.
func bind(ctx: DungeonContext) -> void:
	_ctx = ctx
	_header.bind(ctx)
	_minimap.bind(ctx)
	_vitals.bind(ctx)
	_conditions.bind(ctx)
	_hotbar.bind(ctx)
	_cast_panel.bind(ctx)
	_in_view.bind(ctx)
	_log.bind(ctx.messages if ctx != null else null)
	_commands.bind(ctx)
	_party.bind(ctx)
	layout_rows()


## Proposed: Refreshes every row from the run.
func refresh() -> void:
	if _ctx == null or _ctx.run == null:
		return
	_header.refresh()
	_minimap.refresh()
	_hotbar.refresh()
	_in_view.refresh()
	_party.refresh()
	var hero := _ctx.run.player
	if hero != null and hero.conditions != null:
		_conditions.set_conditions(hero.conditions.instances())
	layout_rows()


## Proposed: S15: the hovered or aimed slot's line ("1 · Fireball · 5 MP · CD 2 · R6"); [param dim] for the empty hint.
func set_caption(caption_text: String, dim: bool = false) -> void:
	_caption.theme_type_variation = &"DimLabel" if dim else &"BodyLabel"
	_caption.uppercase = false
	_caption.text = caption_text


## Proposed addition: S15 as a key-hint line in the micro font, upper case ("LOOK · TAB NEXT · V INFO · ENTER GO ·
## ESC").
func set_caption_hint(hint_text: String) -> void:
	_caption.theme_type_variation = &"MicroLabel"
	_caption.uppercase = true
	_caption.text = hint_text


## Proposed addition: The width of [param hint_text] in the key-hint caption's font (MicroLabel), so a hint can be
## chosen that fits the 224-px row instead of being cut by the ellipsis.
func hint_width(hint_text: String) -> float:
	var font := _caption.get_theme_font(&"font", &"MicroLabel")
	if font == null:
		return 0.0
	return font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_caption.get_theme_font_size(&"font_size", &"MicroLabel")).x


## Proposed addition: The caption shown and its variation (tests).
func caption() -> Dictionary:
	return {"text": _caption.text, "variation": _caption.theme_type_variation}


## Proposed addition: Aiming swaps the caption for the cast panel and moves the In-view list to y 338 (3.3 S15', S16).
func set_aiming(aiming: bool) -> void:
	_aiming = aiming
	_caption.visible = not aiming
	_cast_panel.visible = aiming and _cast_panel.visible
	if not aiming:
		_cast_panel.hide_panel()
	layout_rows()


## Proposed: Recomputes Yv and Yl of 3.3 (the In-view list under the caption or the cast panel, the log in the space
## left).
func layout_rows() -> void:
	if _rows == null:
		return
	var height := size.y
	_party.set_compact(height < COMPACT_HEIGHT)
	var shift := _party.block_height()
	_hotbar.position.y = HOTBAR_Y + shift
	_caption.position.y = CAPTION_Y + shift
	_cast_panel.position.y = CAPTION_Y + shift
	var yv := (IN_VIEW_Y_AIMING if _aiming else IN_VIEW_Y) + shift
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


## Proposed addition (UI_DESIGN 13.9): the party block (its frames, Δ).
func party() -> PartyFrames:
	return _party


## Proposed addition: The header rows S1-S6.
func header() -> SidebarHeader:
	return _header


## Proposed addition: The minimap S7.
func minimap() -> Minimap:
	return _minimap


## Proposed addition: The bars S8-S11.
func vitals() -> PlayerVitals:
	return _vitals


## Proposed addition: The conditions row S12.
func conditions() -> ConditionsRow:
	return _conditions


## Proposed addition: The hotbar S13-S14.
func hotbar() -> Hotbar:
	return _hotbar


## Proposed addition: The cast panel S15'.
func cast_panel() -> CastPanel:
	return _cast_panel


## Proposed addition: The In-view list S16.
func in_view() -> InViewList:
	return _in_view


## Proposed addition: The log S17.
func log_view() -> SidebarLog:
	return _log


## Proposed addition: The command buttons S18.
func commands() -> CommandButtons:
	return _commands
