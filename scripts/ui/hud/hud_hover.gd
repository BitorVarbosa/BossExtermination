class_name HudHover
extends RefCounted
## Gives a plain HUD control (a sidebar row, a bar, a chip, a button) its tooltip through the Overlay's one tooltip
## system (UI_DESIGN 5.1, 5.6.6): on mouse entry the provider builds a TooltipContent and the Overlay shows it after its
## delay, on exit it hides; the Overlay hides it on any press, a drag, a menu or a modal. Slots use SlotView's own
## tooltip_provider instead. Controls never set tooltip_text, so Godot's native tooltip never appears. Never
## instantiated.

const _META := &"_hud_hover_provider"


## Shows [param provider]'s tooltip ([code]func() -> TooltipContent[/code], null = none) while the pointer is over
## [param control]; the control's mouse filter becomes PASS when it ignored the mouse, so it can be hovered while its
## parent still gets the clicks it does not handle. Attaching again replaces the provider.
static func attach(control: Control, provider: Callable) -> void:
	if control == null:
		return
	if control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	var had := control.has_meta(_META)
	control.set_meta(_META, provider)
	if had:
		return
	control.mouse_entered.connect(_on_entered.bind(control))
	control.mouse_exited.connect(_on_exited.bind(control))


## Shows [param control]'s tooltip now (after the delay) if it has a provider and the provider gives one.
static func show(control: Control, immediate: bool = false) -> void:
	if control == null or not control.has_meta(_META) or not control.is_inside_tree():
		return
	var provider: Callable = control.get_meta(_META)
	if not provider.is_valid():
		return
	var content: Variant = provider.call()
	if content is TooltipContent:
		Overlay.show_tooltip(control, content as TooltipContent, immediate)


## Rebuilds [param control]'s tooltip in place when it is the one shown (its model changed).
static func refresh(control: Control) -> void:
	if control == null or not control.has_meta(_META) or not Overlay.is_tooltip_owner(control):
		return
	var provider: Callable = control.get_meta(_META)
	if not provider.is_valid():
		return
	var content: Variant = provider.call()
	if content is TooltipContent:
		Overlay.refresh_tooltip(control, content as TooltipContent)
	else:
		Overlay.hide_tooltip(control)


static func _on_entered(control: Control) -> void:
	if control.get_viewport() != null and control.get_viewport().gui_is_dragging():
		return
	show(control)


static func _on_exited(control: Control) -> void:
	if is_instance_valid(control):
		Overlay.hide_tooltip(control)
