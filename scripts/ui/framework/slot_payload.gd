class_name SlotPayload
extends RefCounted
## The drag data of a slot (ARCHITECTURE §10.1, UI_DESIGN 6.6): what is dragged and from where, so the drop target
## (a bag slot, a paperdoll slot, a hotbar slot, the world drop zone) can decide and the owner can act on stable
## references: the stack uid of an item (never a slot index alone: positions change), the definition, and the slot it
## came from. Built by SlotView._get_drag_data; drop rules belong to the windows and the HUD, never to the slot.

## Source surface: a bag slot.
const KIND_BAG := &"bag"
## Source surface: a stash slot.
const KIND_STASH := &"stash"
## Source surface: a paperdoll (equipment) slot.
const KIND_EQUIP := &"equip"
## Source surface: a hotbar binding.
const KIND_HOTBAR := &"hotbar"
## Source surface: a Skills-tab row (a skill).
const KIND_SKILL := &"skill"

## Where the drag started ([constant KIND_BAG], [constant KIND_STASH], [constant KIND_EQUIP],
## [constant KIND_HOTBAR], [constant KIND_SKILL], or another surface's name).
var kind: StringName = &""
## The control the drag started from (a SlotView, a skill row).
var source: Object = null
## The slot index in its surface (bag or stash slot, Enums.EquipSlot value, hotbar index; -1 = none).
var index: int = -1
## The dragged item stack's uid (0 for skills and bindings without a stack).
var uid: int = 0
## The dragged definition (an ItemDef or a SkillDef).
var def: Resource = null
## The stack count when dragged.
var count: int = 1
## The icon (what the drag ghost shows).
var texture: Texture2D = null
## Shift was held when the drag started (split, or a quantity picker on transfers).
var split: bool = false
## The drag was cancelled (Esc, a right click, a modal pushed, a drag block, a scene change), not released: set by
## the Overlay before it cancels, so the source's [signal SlotView.drag_ended] can tell a cancel from a drop on
## nothing (a cancelled hotbar drag keeps its binding).
var cancelled: bool = false
## The drop target under the pointer that refused this payload (a SlotView, a DropZone), or null: set by the target's
## _can_drop_data, cleared by the Overlay before every motion and the release. At the drop it names the target that
## refused the release, if any.
var refused_by: Object = null
## The reason [member refused_by] gave ("" when nothing refused).
var refused_reason: String = ""


## A payload of [param from_kind] for [param from_index].
func _init(from_kind: StringName = &"", from_index: int = -1, stack_uid: int = 0, definition: Resource = null) -> void:
	kind = from_kind
	index = from_index
	uid = stack_uid
	def = definition


## Whether the payload came from [param surface] ([constant KIND_BAG]...).
func is_from(surface: StringName) -> bool:
	return kind == surface


## Whether a drag that ended with [param successful] (the source's [signal SlotView.drag_ended]) was released over no
## drop target at all: not accepted, not cancelled and not refused by a slot or zone under the pointer. This is the
## "Hotbar slot → anywhere that is not a slot" row of UI_DESIGN 6.6 (remove the binding).
func released_outside(successful: bool) -> bool:
	return not successful and not cancelled and refused_by == null
