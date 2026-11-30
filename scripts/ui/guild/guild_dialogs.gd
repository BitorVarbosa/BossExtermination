class_name GuildDialogs
extends RefCounted
## The Guild's modal dialogs (UI_DESIGN 13.5, 13.7, 13.17; DECISIONS GU16, GU17), built on the Overlay's dialog:
## Release (a danger dialog whose confirm is a 1-s hold, as deleting a character), Make room (with a full roster: pick
## who leaves, see where the leaver's gear goes and how the payroll changes, then release and sign in one write) and
## Retrain (phase 2: the fee or a Potion of Respec). Each says inline why it cannot go ahead (modals show no
## tooltips, UI_DESIGN 2.4).


## Opens the release dialog of [param uid] for [param screen] (its Release button and Del): the member's line, "A
## released member never comes back.", where its gear goes (SaveManager.release_preview), and [Keep Esc] [Hold to
## release], the hold disabled when the gear has no room. Returns the dialog.
static func open_release(screen: GuildScreen, profile: PlayerProfile, uid: String, guild: GuildConfig) -> GameDialog:
	var member := profile.companion(uid)
	var spec := DialogSpec.new("Release %s?" % member.name)
	spec.danger = true
	spec.line("%s · %s together. A released member never comes back." % [GuildText.class_line(member, guild),
			UiFormat.count_noun(int(member.record.get("runs", 0)), "run")])
	if member.is_spouse():
		spec.line(GuildText.divorce_line(profile, member, guild), MenuText.TONE_WARNING)
	var preview := SaveManager.release_preview(profile.name, uid)
	var blocked := not str(preview.get("reason", "")).is_empty()
	spec.line(gear_line(member, preview, profile.name), MenuText.TONE_DANGER if blocked else &"")
	spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"release", "Hold to release", DialogSpec.STYLE_HOLD, Callable(), "", true)
	spec.cancelled_by(&"keep")
	spec.focused(&"keep")
	var dialog := Overlay.dialog(spec)
	if blocked and dialog.button_node(&"release") != null:
		dialog.button_node(&"release").disabled = true
	var on_button := func(id: StringName) -> void:
		if id != &"release":
			return
		var error := screen.release_member(uid)
		if error.is_empty():
			dialog.close(&"release")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Where the gear goes, for the dialogs: "Its 5 items go to Aria's bag (9/25 → 14/25).", "… 3 to the bag and 2 to the
## stash.", "Nothing to carry." or the refusal ("No room for 5 items: make room in your bag or the stash first.").
static func gear_line(member: CompanionRecord, preview: Dictionary, hero_name: String) -> String:
	var items := (preview.get("items", PackedStringArray()) as PackedStringArray).size()
	if items == 0:
		return "%s carries nothing." % member.name
	var left := int(preview.get("left", 0))
	if left > 0:
		return "No room for %s: make room in your bag or the stash first." % UiFormat.count_noun(left, "item")
	var to_bag := int(preview.get("to_bag", 0))
	var to_stash := int(preview.get("to_stash", 0))
	var noun := UiFormat.count_noun(to_bag + to_stash, "item")
	if to_stash == 0:
		return "Its %s go to %s's bag (%d/25 » %d/25)." % [noun, hero_name, int(preview.get("bag_used", 0)),
				int(preview.get("bag_after", 0))]
	if to_bag == 0:
		return "Its %s go to the stash." % noun
	return "Its %s go to %s's bag (%d) and the stash (%d)." % [noun, hero_name, to_bag, to_stash]


## Opens Make room for [param applicant] (UI_DESIGN 13.5): one choice per member, the cheapest chosen first; the
## leaver's gear line and the payroll change follow the choice; [Back Esc] and [Release and sign Y · free Enter], which
## releases and signs in one write (SaveManager.sign with the leaver). Returns the dialog.
static func open_make_room(screen: GuildScreen, profile: PlayerProfile, applicant: Applicant,
		guild: GuildConfig) -> GameDialog:
	var spec := DialogSpec.new("Make room for %s" % applicant.record.name)
	spec.width = 568
	spec.line("Your roster is full. Pick who leaves for good. %s signs for free." % applicant.record.name)
	var extra := VBoxContainer.new()
	extra.add_theme_constant_override(&"separation", 6)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 4)
	extra.add_child(grid)
	var gear := MenuScreen.make_label("", &"BodyLabel")
	gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gear.custom_minimum_size = Vector2(540, 0)
	extra.add_child(gear)
	var change := MenuScreen.make_label("", &"WarningLabel")
	change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	change.custom_minimum_size = Vector2(540, 0)
	extra.add_child(change)
	spec.extra = extra
	var cheapest := ""
	var lowest := -1
	for member: CompanionRecord in profile.companions:
		var wage := Payroll.wage_of(member, guild)
		# DECISIONS MA15: the spouse's halved wage must not make it the default leaver.
		if member.is_spouse() and profile.companions.size() > 1:
			continue
		if lowest < 0 or wage < lowest:
			lowest = wage
			cheapest = member.uid
	var state := {"leaver": cheapest}
	var buttons: Array[GuildRow] = []
	spec.button(&"back", "Back", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	var confirm_text := "Release and sign %s · free" % applicant.record.name
	spec.button(&"sign", confirm_text, DialogSpec.STYLE_DANGER, Callable(), "Enter", true)
	spec.cancelled_by(&"back")
	var refresh := func() -> void:
		var leaver := profile.companion(str(state["leaver"]))
		for button: GuildRow in buttons:
			button.set_pressed_no_signal(button.key == state["leaver"])
		if leaver == null:
			return
		var preview := SaveManager.release_preview(profile.name, leaver.uid)
		gear.text = "%s leaves for good. A released member never comes back. %s" % [leaver.name,
				gear_line(leaver, preview, profile.name)]
		if leaver.is_spouse():
			gear.text += " " + GuildText.divorce_line(profile, leaver, guild)
		var bench_now := Payroll.bench_of(leaver, guild)
		var bench_then := applicant.bench(guild)
		change.text = ("Bench pay while %s stays home: %d » %d (%s a run). %s's wage, each run in the party: %d (%s's "
				+ "was %d).") % [applicant.record.name, bench_now, bench_then, UiFormat.signed(bench_then - bench_now),
				applicant.record.name, applicant.wage(guild), leaver.name, Payroll.wage_of(leaver, guild)]
		# Lambdas capture locals by value: the dialog is read from the shared state, set once it exists.
		var shown := state.get("dialog") as GameDialog
		var confirm := shown.button_node(&"sign") if shown != null else null
		if confirm != null:
			confirm.disabled = not str(preview.get("reason", "")).is_empty()
	for member: CompanionRecord in profile.companions:
		var button := GuildRow.new(&"ApplicantCard", Vector2(178, 44))
		button.key = member.uid
		button.put(MenuScreen.make_label(member.name, &"BodyLabel"), Vector2(6, 4), Vector2(166, 15))
		button.put(MenuScreen.make_label("%s · %d · %d" % [GuildText.micro_line(member, guild),
				Payroll.wage_of(member, guild), Payroll.bench_of(member, guild)], &"MicroLabel"), Vector2(6, 24),
				Vector2(166, 11))
		button.pressed.connect(func() -> void:
			state["leaver"] = button.key
			refresh.call())
		button.focus_entered.connect(func() -> void:
			state["leaver"] = button.key
			refresh.call())
		grid.add_child(button)
		buttons.append(button)
	if not buttons.is_empty():
		var chain: Array[Control] = []
		for button: GuildRow in buttons:
			chain.append(button)
		MenuScreen.chain_focus(chain, true)
		for button: GuildRow in buttons:
			if button.key == cheapest:
				spec.focus_on(button)
	var dialog := Overlay.dialog(spec)
	state["dialog"] = dialog
	refresh.call()
	var on_button := func(id: StringName) -> void:
		if id != &"sign":
			return
		var error := screen.sign_applicant(applicant, str(state["leaver"]))
		if error.is_empty():
			dialog.close(&"sign")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Proposed addition (UI_DESIGN 16.3; DECISIONS MA3, MA4): opens the wedding dialog of [param uid]: what the wage and
## bench pay become, the fee against the treasury, and that each divorce doubles the hero's next wedding; [Not now Esc]
## and [Marry · 100 Enter], focused, which marries through [method GuildScreen.marry_member] (a failed write stays
## open with the error). The caller has checked that the wedding can go ahead (Marriage.marry_reason). Returns the
## dialog.
static func open_wedding(screen: GuildScreen, profile: PlayerProfile, uid: String, guild: GuildConfig) -> GameDialog:
	var member := profile.companion(uid)
	var spec := DialogSpec.new("Marry %s?" % member.name)
	var member_trait := guild.trait_def(member.trait_id) if guild != null else null
	var wage := Payroll.wage_of(member, guild)
	var bench := Payroll.bench_of(member, guild)
	var half_wage := Payroll.wage(member.level, member_trait, guild, true)
	var half_bench := Payroll.bench(member.level, member_trait, guild, true)
	var fee := Marriage.wedding_fee(profile, guild)
	spec.line("%s's wage drops from %d to %d a run, and the bench pay from %d to %d." % [member.name, wage, half_wage,
			bench, half_bench])
	spec.line("The wedding costs %d (treasury %d » %d)." % [fee, profile.gold, profile.gold - fee])
	spec.line("A divorce is free, but each one doubles the price of %s's next wedding." % profile.name,
			MenuText.TONE_MUTED)
	spec.button(&"not_now", "Not now", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"marry", "Marry · %d" % fee, DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	spec.cancelled_by(&"not_now")
	spec.focused(&"marry")
	var dialog := Overlay.dialog(spec)
	var on_button := func(id: StringName) -> void:
		if id != &"marry":
			return
		var error := screen.marry_member(uid)
		if error.is_empty():
			dialog.close(&"marry")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Proposed addition (UI_DESIGN 16.4; DECISIONS MA5): opens the divorce dialog of the spouse [param uid], a danger
## dialog like Release: the ex stays at the full wage, and what the hero's next wedding will cost; [Keep Esc] and
## [Hold to divorce]. Returns the dialog.
static func open_divorce(screen: GuildScreen, profile: PlayerProfile, uid: String, guild: GuildConfig) -> GameDialog:
	var member := profile.companion(uid)
	var member_trait := guild.trait_def(member.trait_id) if guild != null else null
	var spec := DialogSpec.new("Divorce %s?" % member.name)
	spec.danger = true
	spec.line("%s stays in the guild at the full wage: %d a run, bench pay %d." % [member.name,
			Payroll.wage(member.level, member_trait, guild), Payroll.bench(member.level, member_trait, guild)])
	spec.line(GuildText.next_wedding(profile, guild), MenuText.TONE_WARNING)
	spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"divorce", "Hold to divorce", DialogSpec.STYLE_HOLD, Callable(), "", true)
	spec.cancelled_by(&"keep")
	spec.focused(&"keep")
	var dialog := Overlay.dialog(spec)
	var on_button := func(id: StringName) -> void:
		if id != &"divorce":
			return
		var error := screen.divorce_member(uid)
		if error.is_empty():
			dialog.close(&"divorce")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Opens the Retrain dialog of [param uid] (UI_DESIGN 13.17; DECISIONS GU7, GU17): the member's line, the focus it moves
## from and to, the attributes that change, then [Keep Esc], [Use a Potion of Respec R] (only when the bag or the stash
## holds one) and [Pay 100 Enter] (disabled, with the treasury's line, when it lacks the fee). Returns the dialog.
static func open_retrain(screen: GuildScreen, profile: PlayerProfile, uid: String, guild: GuildConfig) -> GameDialog:
	var member := profile.companion(uid)
	var archetype := guild.archetype(member.archetype_id) if guild != null else null
	var current := archetype.focus(member.focus_id) if archetype != null else null
	var target := RosterOps.other_focus(member, guild)
	var fee := Payroll.retrain_fee(member, guild)
	var spec := DialogSpec.new("Retrain %s?" % member.name)
	spec.width = 360
	if current != null and target != null:
		spec.line("%s · level %d · from %s (%s) to %s (%s)." % [GuildText.archetype_name(member, guild), member.level,
				current.display_name, current.ratio_text(), target.display_name, target.ratio_text()])
	var change := GuildText.retrain_line(member, target, guild, DB.config)
	spec.line("Every point is spent again" + (": %s." % change if not change.is_empty() else "."), MenuText.TONE_MUTED)
	var source := SaveManager.respec_potion_source(profile.name)
	if not source.is_empty():
		spec.line("A POTION OF RESPEC IS IN YOUR %s" % ("BAG" if source == "bag" else "STASH"), MenuText.TONE_MUTED)
	var short := profile.gold < fee
	if short:
		spec.line("Your treasury holds %d." % profile.gold, MenuText.TONE_DANGER)
	spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	if not source.is_empty():
		spec.button(&"potion", "Use a Potion of Respec", DialogSpec.STYLE_ACTION, Callable(), "R", true)
		spec.shortcut(&"potion", KEY_R)
	spec.button(&"pay", "Pay %d" % fee, DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	spec.cancelled_by(&"keep")
	spec.focused(&"keep" if short and source.is_empty() else (&"potion" if short else &"pay"))
	var dialog := Overlay.dialog(spec)
	if short and dialog.button_node(&"pay") != null:
		dialog.button_node(&"pay").disabled = true
	var on_button := func(id: StringName) -> void:
		if id != &"pay" and id != &"potion":
			return
		var error := screen.retrain_member(uid, id == &"potion")
		if error.is_empty():
			dialog.close(id)
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Addition (UI_DESIGN 18.3; DECISIONS HL3): opens the build dialog of [param room] for [param profile]: what it costs
## once against the treasury, what it will do for this guild, "A room is never sold back.", and [Not now Esc]
## [Build Enter]; Build calls [method GuildScreen.build_room], whose refusal or write error stays in the dialog.
## Returns the dialog.
static func open_build(screen: GuildScreen, profile: PlayerProfile, room: HallRoomDef, guild: GuildConfig) -> GameDialog:
	var spec := DialogSpec.new("Build the %s?" % GuildHall.room_label(room))
	spec.width = 340
	spec.icon = room.icon
	for line: Dictionary in GuildText.build_lines(room, profile, guild):
		spec.line(str(line["text"]), line["tone"])
	spec.button(&"not_now", "Not now", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"build", "Build · %d" % maxi(0, room.cost), DialogSpec.STYLE_PRIMARY, Callable(), "Enter", true)
	spec.cancelled_by(&"not_now")
	spec.focused(&"build")
	var dialog := Overlay.dialog(spec)
	var room_id := String(room.id)
	var on_button := func(id: StringName) -> void:
		if id != &"build":
			return
		var error := screen.build_room(room_id)
		if error.is_empty():
			dialog.close(&"build")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog


## Addition (UI_DESIGN 24.4; DECISIONS PE7): "Release Nibbles?": it goes back to the wild, final; [Keep Esc] and
## [Release Enter] (danger), the focus on Release (the 0.25-s guard keeps a held Del from confirming). Release calls [method GuildScreen.release_pet].
static func open_release_pet(screen: GuildScreen, profile: PlayerProfile, pet: PetRecord) -> GameDialog:
	var spec := DialogSpec.new("Release %s?" % pet.name)
	spec.width = 300
	spec.line("It goes back to the wild. This cannot be undone.")
	if profile != null and profile.pet_last == pet.uid:
		spec.line("Next run starts without a pet.", MenuText.TONE_MUTED)
	spec.button(&"keep", "Keep", DialogSpec.STYLE_ACTION, Callable(), "Esc")
	spec.button(&"release", "Release", DialogSpec.STYLE_DANGER, Callable(), "Enter", true)
	spec.cancelled_by(&"keep")
	spec.focused(&"release")
	var dialog := Overlay.dialog(spec)
	var uid := pet.uid
	var on_button := func(id: StringName) -> void:
		if id != &"release":
			return
		var error := screen.release_pet(uid)
		if error.is_empty():
			dialog.close(&"release")
		else:
			dialog.set_error(error)
	dialog.button_activated.connect(on_button)
	return dialog
