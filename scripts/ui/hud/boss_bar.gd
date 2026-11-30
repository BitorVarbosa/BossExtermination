class_name BossBar
extends PanelContainer
## The boss bar (GDD §15.3, §16.9; BE phase C3): top-centre of the free rect at y 8, min(320, free width − 16) × 26,
## while the boss is in view or hunts the hero (awake and noticed it; a raid later). Its full name in the hunt's colour
## and its HP numbers on the first line, the HP bar (with DD's loss ghost and knock) on the second, the state chips on
## the right (WARDED in the hunt's colour, pulsing; ASLEEP; GUARD n waits for a boss with Guard) and its phase ticks on the bar (Frenzy at 50 %).
## It slides in 8 px from above (SNAP) and fades in over 0.12 s; hovering it shows the boss's tooltip. The objective
## tracker hides where they would overlap (the HUD's rule).
##
## It shows the replayed picture: the HUD feeds it the boss's replayed HP ([method set_health]) and refreshes its
## presence and chips at idle ([method refresh]).

## The bar's top, height and widest width (GDD §15.3).
const TOP := 8
const HEIGHT := 26
const MAX_WIDTH := 320
## The HP bar's height under the name line.
const BAR_HEIGHT := 6
## The slide-in (GDD §16.9: an 8-px SNAP) and the fade.
const SLIDE := 8.0
const FADE_SECONDS := 0.12
## The WARDED chip's pulse period.
const WARD_PULSE := 1.2

var _ctx: WorldContext = null
var _name: Label
var _numbers: Label
var _chips: HBoxContainer
var _bar: ValueBar
var _ticks: Control
var _showing: bool = false
var _boss_id: int = 0
var _free: Rect2 = Rect2()
var _ward_chip: UiChip = null


func _init() -> void:
	theme_type_variation = &"CastPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	clip_contents = false
	var column := Control.new()
	column.name = "Content"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_name = Label.new()
	_name.name = "BossName"
	_name.theme_type_variation = &"HuntMicroLabel"
	_name.uppercase = true
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_name)
	_numbers = Label.new()
	_numbers.name = "Numbers"
	_numbers.theme_type_variation = &"MicroLabel"
	_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_numbers)
	_chips = HBoxContainer.new()
	_chips.name = "Chips"
	_chips.theme_type_variation = &"GapRow"
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_chips)
	_bar = ValueBar.new()
	_bar.name = "Health"
	_bar.bar_style = &"MiniHpBar"
	_bar.show_text = false
	_bar.is_health = true
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_bar)
	_ticks = Control.new()
	_ticks.name = "Ticks"
	_ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticks.draw.connect(_draw_ticks)
	column.add_child(_ticks)
	set_process(false)


## Binds the bar to [param ctx]'s hunt (it never shows in a bare arena run).
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	HudHover.attach(self, _tip)
	_showing = false
	visible = false


## Places the bar in [param free_rect] (canvas coordinates of the map area).
func place(free_rect: Rect2) -> void:
	_free = free_rect
	var width := floorf(minf(MAX_WIDTH, free_rect.size.x - 16.0))
	var rect := Rect2(floorf(free_rect.position.x + (free_rect.size.x - width) / 2.0), TOP, width, HEIGHT)
	position = rect.position
	size = rect.size
	custom_minimum_size = rect.size
	_layout()


## The bar's rect in canvas coordinates while it shows (the tracker's overlap test), else an empty rect.
func shown_rect() -> Rect2:
	return Rect2(global_position, size) if _showing else Rect2()


## Whether the bar shows (tests).
func is_showing() -> bool:
	return _showing


## The name and the chips shown (tests, captures).
func texts() -> Dictionary:
	var chips := PackedStringArray()
	for chip: Node in _chips.get_children():
		if chip is UiChip:
			chips.append((chip as UiChip).text)
	return {"name": _name.text, "numbers": _numbers.text, "chips": chips}


## The boss's replayed HP (the HUD at each HP beat of the boss).
func set_health(current: float, maximum: float, animate: bool = true) -> void:
	_bar.set_values(current, maximum, animate)
	_numbers.text = UiFormat.pair(current, maximum, true, current > 0.0)
	if animate and _showing:
		var pixels := UiMotion.loss_knock(_bar.current, current, maximum)
		if pixels > 0:
			UiMotion.knock(_bar, pixels)


## The boss's entity id while known (0 before it spawns).
func boss_id() -> int:
	return _boss_id


## Shows or hides the bar from the hunt (the boss in view, or awake and hunting the hero) and refreshes its chips.
func refresh() -> void:
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null and _ctx.run != null else null
	var boss := session.boss_spawn.boss() if session != null and session.boss_spawn != null else null
	_boss_id = boss.id if boss != null else 0
	var wanted := session != null and boss != null and boss.is_alive() and _wanted(session, boss)
	if wanted != _showing:
		_showing = wanted
		if wanted:
			_appear()
		else:
			visible = false
	if not wanted:
		return
	_name.text = session.boss_def.full_name()
	_name.self_modulate = UiPalette.hunt()
	var hp := _ctx.replay.displayed_hp(boss.id) if _ctx.replay != null else \
			Vector2(boss.stats.hp.current, boss.stats.hp.maximum())
	set_health(hp.x, hp.y, false)
	_refresh_chips(session)
	_ticks.queue_redraw()
	HudHover.refresh(self)


func _wanted(session: WorldSession, boss: Entity) -> bool:
	var map := session.current_floor
	if map != null and map.in_bounds(boss.cell) and map.is_visible(boss.cell):
		return true
	return session.boss_spawn.is_awake() and boss.brain != null and boss.brain.noticed \
			and HuntStatus.boss_seen(session)


func _appear() -> void:
	visible = true
	_layout()
	if UiMotion.motion_off():
		modulate.a = 1.0
		return
	UiMotion.fade_in(self, FADE_SECONDS)
	UiMotion.spring_in(self, Vector2(0.0, -SLIDE), UiSpring.Preset.SNAP)


func _refresh_chips(session: WorldSession) -> void:
	for chip: Node in _chips.get_children():
		chip.queue_free()
		_chips.remove_child(chip)
	_ward_chip = null
	var def := session.boss_def
	if def.gate == Enums.Gate.INVULNERABLE_UNTIL and session.gate != null and not session.gate.is_open():
		_ward_chip = _chip(HuntStatus.CHIP_WARDED, &"GateChip")
		_ward_chip.tint = UiPalette.hunt()
	if not session.boss_spawn.is_awake():
		_chip(HuntStatus.CHIP_ASLEEP, &"ChipDim")
	set_process(_ward_chip != null)
	_layout()


func _chip(text: String, variation: StringName) -> UiChip:
	var chip := UiChip.new(text, variation)
	_chips.add_child(chip)
	return chip


func _process(_delta: float) -> void:
	if _ward_chip == null or not is_instance_valid(_ward_chip):
		set_process(false)
		return
	var alpha := 1.0 if UiMotion.reduce_flashing() else 0.6 + 0.4 * cos(TAU * UiMotion.now() / WARD_PULSE)
	_ward_chip.modulate.a = alpha


func _layout() -> void:
	var content := get_child(0) as Control
	var box := get_theme_stylebox(&"panel")
	var left := box.get_margin(SIDE_LEFT) if box != null else 4.0
	var top := box.get_margin(SIDE_TOP) if box != null else 2.0
	var inner := Vector2(size.x - (box.get_minimum_size().x if box != null else 8.0), 0.0)
	content.position = Vector2(left, top)
	var chips_width := _chips.get_combined_minimum_size().x
	_name.position = Vector2(0, 0)
	_name.size = Vector2(maxf(inner.x - chips_width - 48.0, 24.0), 11)
	_numbers.position = Vector2(_name.size.x, 0)
	_numbers.size = Vector2(44, 11)
	_chips.position = Vector2(inner.x - chips_width, -1)
	_chips.size = Vector2(chips_width, 13)
	_bar.position = Vector2(0, size.y - top * 2.0 - BAR_HEIGHT)
	_bar.size = Vector2(inner.x, BAR_HEIGHT)
	_bar.custom_minimum_size = _bar.size
	_ticks.position = _bar.position
	_ticks.size = _bar.size


# The phase ticks: a 1-px mark at each phase's HP share (Morvath's Frenzy at 50 %).
func _draw_ticks() -> void:
	var session := HuntStatus.session_of(_ctx.run) if _ctx != null and _ctx.run != null else null
	if session == null or session.boss_def == null:
		return
	var ink := UiPalette.hunt()
	for phase: BossPhase in session.boss_def.phases:
		if phase == null or phase.hp_at_or_below <= 0.0 or phase.hp_at_or_below >= 1.0:
			continue
		var x := floorf(_ticks.size.x * phase.hp_at_or_below)
		_ticks.draw_rect(Rect2(x, -2, 1, _ticks.size.y + 4), ink)


func _tip() -> TooltipContent:
	if _ctx == null or _ctx.run == null or _boss_id == 0:
		return null
	var boss := _ctx.run.registry.get_entity(_boss_id) if _ctx.run.registry != null else null
	if boss == null:
		return null
	var content := HudTooltips.enemy_tip(boss, _ctx, "V: DETAILS")
	if content == null:
		return null
	content.placement = TooltipContent.Placement.MENU
	content.bounds_rect = _ctx.hud.map_area_rect() if _ctx.hud != null else Rect2()
	return content
