class_name PlayerVitals
extends Control
## Sidebar rows S8-S11 (UI_DESIGN 3.3, 4.22, 6.11, 8.4; DECISIONS G9, G10, G12): the HP, MP and XP ValueBars and the
## RegenStrip (M4), with the threat stripe and "-8" (RunQueries.incoming_if_wait), the mana cost ghost, the heal
## preview, the recent-loss ghost and the low-HP pulse. Values follow the replayed HP and MANA beats, never ahead of the
## picture.
##
## The block is the 224×52 rect at sidebar-local (8, 120) (GDD §15.2 H7-H10, 16 px under DD's): HP (0, 0, 224, 15), the
## pool (0, 18, 224, 15), the regeneration
## strip (0, 34, 224, 2) and XP (0, 39, 224, 13), which are canvas y 120, 138, 154 and 159 at every height. BE phase
## C3: the pool bar is the character's resource, ENERGY (EnergyBar) or MANA (ManaBar), [method set_pool].
##
## Addition (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): a replayed hit knocks the HP bar's drawing down by the
## share of the health it took (UiMotion.loss_knock), in place of milestone 20's 1-px jolt.

## Proposed addition: The HP bar's rect inside the block (UI_DESIGN 3.3 S8).
const HP_RECT := Rect2(0, 0, 224, 15)
## Proposed addition: The MP bar's rect (S9).
const MP_RECT := Rect2(0, 18, 224, 15)
## Proposed addition: The regeneration strip's rect (S10).
const REGEN_RECT := Rect2(0, 34, 224, 2)
## Proposed addition: The XP bar's rect (S11).
const XP_RECT := Rect2(0, 39, 224, 13)
## Proposed addition: The XP bar's text at the level cap.
const MAX_LEVEL_TEXT := "MAX LEVEL"

var _ctx: WorldContext = null
var _hp: ValueBar
var _mp: ValueBar
var _regen: RegenStrip
var _xp: ValueBar
var _threat_amount: float = 0.0
var _level_tween: Tween = null
var _pending_xp: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_hp = _bar(&"HpBar", "HP", HP_RECT)
	_hp.is_health = true
	_mp = _bar(&"MpBar", "MP", MP_RECT)
	_regen = RegenStrip.new()
	_regen.position = REGEN_RECT.position
	_regen.size = REGEN_RECT.size
	_regen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_regen)
	_xp = _bar(&"XpBar", "XP", XP_RECT)
	_xp.centered_text = true
	# Milestone 20 step 4 (UI_DESIGN 32.6): the XP numbers count up as the bar fills.
	_xp.count_text = true


## Proposed: Binds the bars.
func bind(ctx: WorldContext) -> void:
	_ctx = ctx
	HudHover.attach(_hp, _tip.bind(HudTooltips.ELEMENT_HP))
	HudHover.attach(_mp, _tip.bind(HudTooltips.ELEMENT_MP))
	HudHover.attach(_xp, _tip.bind(HudTooltips.ELEMENT_XP))
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	if ctx != null and ctx.run != null:
		set_pool(HudTooltips.uses_energy(ctx.run), HuntStatus.is_hunt(ctx.run))


## BE phase C3 (GDD §15.2 H8): the pool bar of the character's resource: "ENERGY 9/18" (EnergyBar, the Warden's and
## the Ranger's) or "MANA 23/31" (ManaBar); [param hunt] false keeps DD's "MP" (the engine's arena runs).
func set_pool(energy: bool, hunt: bool = true) -> void:
	_mp.bar_style = &"EnergyBar" if energy else &"ManaBar"
	_mp.caption = "ENERGY" if energy else ("MANA" if hunt else "MP")
	_hp.caption = "HP"
	_mp.queue_redraw()


## BE phase C3: the pool bar's caption ("ENERGY", "MANA"; tests).
func pool_caption() -> String:
	return _mp.caption


## Proposed: The HP bar (S8).
func set_health(current: float, maximum: float, animate: bool = true) -> void:
	var before := _hp.current
	_hp.set_values(current, maximum, animate)
	HudHover.refresh(_hp)
	# Milestone 20 step 6 (UI_DESIGN 32.6 "HP bars"): a hit of a quarter of the health or more shook the bar's frame
	# 1 px. Milestone 21 step 1 (UI_DESIGN 33.2): the bar is knocked down by the share lost instead (10–25 % 1 px,
	# 25–50 % 2 px, half or more 3 px; KNOCK, its drawing only).
	var pixels := UiMotion.loss_knock(before, current, maximum)
	if animate and pixels > 0 and _hp.is_inside_tree():
		UiMotion.knock(_hp, pixels)


## Addition (milestone 20 step 6): whether a fall from [param before] to [param after] of [param maximum] is a heavy
## hit (UI_DESIGN 32.6: 25 % of the health or more), which shakes the HP bar's frame.
static func is_heavy_hit(before: float, after: float, maximum: float) -> bool:
	return maximum > 0.0 and before - after >= HEAVY_HIT * maximum


## Addition (milestone 20 step 6): the share of the health a heavy hit takes.
const HEAVY_HIT := 0.25


## Proposed: The MP bar (S9).
func set_mana(current: float, maximum: float, animate: bool = true) -> void:
	_mp.set_values(current, maximum, animate)
	HudHover.refresh(_mp)


## Proposed: The XP bar (S11): "XP 45/132", "MAX LEVEL" at the cap; the fill tweens over 0.30 s. While a level-up
## plays (4.22) the values wait for its end, so a reconciliation never cuts the fill and the flashes short.
func set_xp(xp_value: int, next_level_xp: int, at_max_level: bool, animate: bool = true) -> void:
	if is_leveling_up():
		_pending_xp = [xp_value, next_level_xp, at_max_level]
		return
	_apply_xp(xp_value, next_level_xp, at_max_level, animate)


## Proposed addition: Whether the XP bar's level-up beat is playing.
func is_leveling_up() -> bool:
	return _level_tween != null and _level_tween.is_valid() and _level_tween.is_running()


func _apply_xp(xp_value: int, next_level_xp: int, at_max_level: bool, animate: bool) -> void:
	if at_max_level:
		_xp.text_override = MAX_LEVEL_TEXT
		_xp.set_values(1.0, 1.0, false)
		return
	_xp.text_override = ""
	_xp.set_values(float(xp_value), float(maxi(next_level_xp, 1)), animate)


## Proposed: The regeneration strip (S10): rounds since the last regenerated point out of [param interval].
func set_regen(rounds_since: int, interval: int, shown: bool) -> void:
	_regen.set_progress(clampi(rounds_since, 0, maxi(interval, 0)), maxi(interval, 1))
	_regen.shown = shown and interval > 0


## Proposed: The HP bar's threat stripe and "-N" (6.11); 0 hides it (and the Threat preview setting off).
func set_threat(amount: float) -> void:
	_threat_amount = maxf(amount, 0.0)
	_hp.set_threat(_threat_amount if _threat_shown() else 0.0)


## Proposed: The MP cost ghost of a hovered or aimed skill or wand (S9).
func set_cost_preview(cost: float, affordable: bool) -> void:
	_mp.set_cost(cost, affordable)


## Proposed: The HP gain segment of a hovered or aimed heal (S8).
func set_heal_preview(gain: float) -> void:
	_hp.set_gain(gain)


## Proposed: Removes the cost and heal previews (the threat stripe stays).
func clear_previews() -> void:
	_mp.set_cost(0.0)
	_hp.set_gain(0.0)


## Proposed: 4.22 step 1: the XP bar fills to 100 % (0.30 s), flashes white twice (not with Reduce flashing), then drops
## to the new progress: [param next_xp] of [param next_max] (addition; -1 reads the run's profile), "MAX LEVEL" when
## [param at_max_level].
func play_level_up(next_xp: int = -1, next_max: int = -1, at_max_level: bool = false) -> void:
	var value := next_xp
	var top := next_max
	if (value < 0 or top < 0) and _ctx != null and _ctx.run != null and HeroProgress.has_hero(_ctx.run):
		value = HeroProgress.xp(_ctx.run)
		top = _ctx.run.experience.xp_for_next() if _ctx.run.experience != null else 1
		at_max_level = _ctx.run.experience != null and _ctx.run.experience.is_max_level()
	_xp.text_override = ""
	_pending_xp = [value, top, at_max_level] if at_max_level else []
	_level_tween = _xp.play_level_up(float(maxi(value, 0)), float(maxi(top, 1)))
	_level_tween.finished.connect(_on_level_up_finished)


## Proposed addition: The HP bar (tests, captures).
func health_bar() -> ValueBar:
	return _hp


## Proposed addition: The MP bar.
func mana_bar() -> ValueBar:
	return _mp


## Proposed addition: The XP bar.
func xp_bar() -> ValueBar:
	return _xp


## Proposed addition: The regeneration strip.
func regen_strip() -> RegenStrip:
	return _regen


func _bar(style: StringName, caption_text: String, rect: Rect2) -> ValueBar:
	var bar := ValueBar.new()
	bar.bar_style = style
	bar.caption = caption_text
	bar.position = rect.position
	bar.size = rect.size
	bar.custom_minimum_size = rect.size
	add_child(bar)
	return bar


func _on_level_up_finished() -> void:
	_level_tween = null
	if _pending_xp.size() == 3:
		var pending := _pending_xp
		_pending_xp = []
		_apply_xp(int(pending[0]), int(pending[1]), bool(pending[2]), false)


func _threat_shown() -> bool:
	return bool(Settings.get_value(Settings.THREAT_PREVIEW))


func _tip(element: StringName) -> TooltipContent:
	return HudTooltips.build(element, _ctx)


func _on_setting_changed(key: StringName) -> void:
	if key == Settings.THREAT_PREVIEW:
		set_threat(_threat_amount)
