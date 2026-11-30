class_name MarketDialogs
extends RefCounted
## The Market's dialogs (UI_DESIGN 14.5; DECISIONS MK11): the Reserve dialog, a standard DialogPanel (4.25) that
## states the locked price, the fee and that it is never refunded, the last day, the slots used after it, and the
## treasury before and after against the next payroll. Never instantiated.


## Opens the Reserve dialog of [param good] on [param screen] for [param profile]; Enter reserves (the screen's
## [method MarketScreen.reserve_selected] path), Esc cancels. Returns the dialog.
static func open_reserve(screen: MarketScreen, profile: PlayerProfile, good: MarketGood, stock: MarketStock,
		market: MarketRules) -> GameDialog:
	var fee := PriceBook.fee(good.price, market)
	var until := MarketCalendar.add_days(stock.date_key, maxi(1, market.reserve_days) - 1)
	var used := MarketState.reserved(profile).size() + 1
	var payroll := SaveManager.market_payroll(profile.name)
	var spec := DialogSpec.new("Reserve %s?" % good.item.display_name)
	spec.icon = good.item.icon
	spec.line("The Market keeps it for you while the stock changes. Its price stays the same.", MenuText.TONE_MUTED)
	spec.line("Price, locked: %d" % good.price)
	if good.news_percent != 0:
		spec.line(("ABOUT %d ON A DAY WITHOUT THE NEWS" % PriceBook.goods_price(good.item.value, 0, good.jitter)),
				MenuText.TONE_MUTED)
	spec.line("Reserve fee, paid now: %d" % fee, MenuText.TONE_WARNING)
	spec.line("%d%% · NOT REFUNDED · NOT TAKEN OFF THE PRICE" % market.fee_percent, MenuText.TONE_MUTED)
	spec.line("Yours to buy until: %s" % MarketCalendar.short_text(until))
	spec.line("Reserved after this: %d of %d" % [used, market.reserve_slots])
	spec.line("Treasury: %d » %d" % [profile.gold, profile.gold - fee])
	if payroll >= 0:
		spec.line("Next payroll · the last party: %d" % payroll, MenuText.TONE_WARNING)
		if profile.gold - fee < payroll:
			spec.line("Short by %d for the next run: sell loot first (Tab), or bring a cheaper party."
					% (payroll - (profile.gold - fee)), MenuText.TONE_WARNING)
	spec.button(&"reserve", "Reserve · %d" % fee, DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	spec.button(&"cancel", "Cancel", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.cancelled_by(&"cancel")
	spec.focused(&"reserve")
	var dialog := Overlay.dialog(spec)
	dialog.button_activated.connect(func(id: StringName) -> void:
		if id != &"reserve":
			return
		var error := screen.reserve_good(good.slot)
		if error.is_empty():
			dialog.close(id)
		else:
			dialog.set_error(error))
	return dialog


## Addition (UI_DESIGN 19.4, DECISIONS SM10, SM18): the salvage dialog for the item [param def] at [param source] /
## [param slot]: what it breaks into and the scrap before and after; [Keep it Esc] (the focus starts there) and a
## danger [Salvage · +2 scrap X] that runs MarketScreen.smith_salvage, closing on success and showing the reason
## on a refusal. X confirms (the Salvage button's key, as on the tab), so Enter on the focused Keep it never salvages.
static func open_salvage(screen: MarketScreen, def: ItemDef, scrap_now: int, gain: int, source: StringName,
		slot: int) -> GameDialog:
	var spec := DialogSpec.new("Salvage the %s?" % def.display_name)
	spec.icon = def.icon
	spec.line("It breaks into %d scrap (scrap %d » %d). The %s is gone for good." % [gain, scrap_now, scrap_now + gain,
		ItemText.type_word(def.base()).to_lower()])
	spec.line(MarketText.salvage_breakdown(def), MenuText.TONE_MUTED)
	spec.button(&"keep", "Keep it", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"salvage", "Salvage · +%d scrap" % gain, DialogSpec.STYLE_DANGER, Callable(), "X", true)
	spec.shortcut(&"salvage", KEY_X)
	spec.cancelled_by(&"keep")
	spec.focused(&"keep")
	var dialog := Overlay.dialog(spec)
	dialog.button_activated.connect(func(id: StringName) -> void:
		if id != &"salvage":
			return
		var error := screen.smith_salvage(source, slot)
		if error.is_empty():
			dialog.close(id)
		else:
			dialog.set_error(error))
	return dialog


## Addition (UI_DESIGN 19.4, DECISIONS SM18): the confirmation of a chancy level (+4, +5) for [param def] with the
## smith's [param offer] (SmithOps.quote): the chance, what a failure loses, that the item keeps its level; [Not now Esc]
## and [Try · 39 · 4 scrap Enter] (the focus starts there) that runs MarketScreen.smith_upgrade.
static func open_chancy(screen: MarketScreen, def: ItemDef, offer: Dictionary, source: StringName,
		slot: int) -> GameDialog:
	var spec := DialogSpec.new("Upgrade to +%d?" % int(offer["level"]))
	spec.icon = def.icon
	spec.line("%d%% chance. A failure loses the %d gold and %d scrap; the %s stays +%d either way." % [
		roundi(float(offer["chance"]) * 100.0), int(offer["gold"]), int(offer["scrap"]), SmithOps.plain_name(def),
		def.plus()])
	spec.button(&"cancel", "Not now", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"try", "Try · %d · %d scrap" % [int(offer["gold"]), int(offer["scrap"])], DialogSpec.STYLE_PRIMARY,
		Callable(), "Enter", true)
	spec.cancelled_by(&"cancel")
	spec.focused(&"try")
	var dialog := Overlay.dialog(spec)
	dialog.button_activated.connect(func(id: StringName) -> void:
		if id != &"try":
			return
		var error := screen.smith_upgrade(source, slot)
		if error.is_empty():
			dialog.close(id)
		else:
			dialog.set_error(error))
	return dialog
