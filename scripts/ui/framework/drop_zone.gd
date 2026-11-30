class_name DropZone
extends Control
## An area that takes slot drags only while one is in progress (UI_DESIGN 6.6): the world drop zone behind the HUD,
## covering the map area, that turns a bag item dropped on the map into a drop at the hero's feet, and removes a
## hotbar binding dragged off the bar. Between drags it ignores the mouse, so the world below gets every click and
## hover; when a drag of a SlotPayload starts it stops the mouse, so a release over the map lands here instead of
## falling through. [member drop_filter] decides (a refusal reason, "" accepts); a refused release reports its reason
## once (the owner toasts it: "Take it off first.") and is recorded in [member SlotPayload.refused_by], so the source
## does not take it for a release over nothing. A cancelled drag (Esc, a right click, a modal) reports nothing. It
## knows no game rules: the owner acts on [signal dropped].

## A payload accepted by [member drop_filter] was dropped at [param at] (this control's coordinates).
signal dropped(payload: SlotPayload, at: Vector2)
## A payload was released over the zone and refused with [param reason].
signal drop_refused(payload: SlotPayload, reason: String)

## [code]func(payload: SlotPayload) -> String[/code]: "" accepts, else the refusal reason. Without a filter every
## payload is accepted.
var drop_filter: Callable = Callable()

var _hover_payload: SlotPayload = null
var _hover_reason: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Whether the zone takes the mouse now (only during a slot drag).
func is_armed() -> bool:
	return mouse_filter == Control.MOUSE_FILTER_STOP


## The refusal reason for [param payload] ("" = it may be dropped here).
func drop_reason(payload: SlotPayload) -> String:
	if not drop_filter.is_valid():
		return ""
	return str(drop_filter.call(payload))


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is SlotPayload):
		return false
	var payload := data as SlotPayload
	var reason := drop_reason(payload)
	_hover_payload = payload if not reason.is_empty() else null
	_hover_reason = reason
	payload.refused_by = null if reason.is_empty() else self
	payload.refused_reason = reason
	return reason.is_empty()


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_clear_hover()
	if data is SlotPayload:
		dropped.emit(data as SlotPayload, at_position)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_DRAG_BEGIN:
			if is_inside_tree() and get_viewport().gui_get_drag_data() is SlotPayload:
				mouse_filter = Control.MOUSE_FILTER_STOP
		NOTIFICATION_DRAG_END:
			# Only when this zone refused the release itself (the payload names the refusing target at the drop).
			if _hover_payload != null and _hover_payload.refused_by == self \
					and not get_viewport().gui_is_drag_successful() and not _was_cancelled():
				drop_refused.emit(_hover_payload, _hover_reason)
			_clear_hover()
			mouse_filter = Control.MOUSE_FILTER_IGNORE
		NOTIFICATION_MOUSE_EXIT:
			if _hover_payload != null and _hover_payload.refused_by == self:
				_hover_payload.refused_by = null
				_hover_payload.refused_reason = ""
			_clear_hover()


func _was_cancelled() -> bool:
	if _hover_payload != null and _hover_payload.cancelled:
		return true
	var overlay := OverlayRef.get_overlay()
	return overlay != null and overlay.drag_was_cancelled()


func _clear_hover() -> void:
	_hover_payload = null
	_hover_reason = ""
