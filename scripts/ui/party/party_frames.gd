class_name PartyFrames
extends Control
## The sidebar's party block (UI_DESIGN 13.9; ARCHITECTURE §20.8, M20): the header "PARTY 2/2" with the orders key, then
## one PartyFrame per member of the run (fallen and dead ones included) in slot order; on compact canvases (H < 500)
## the frames become one row of 72×26 cells. The Sidebar places it at (8, 178) and moves the rows under it down by
## [method block_height] (Δ = 18 + 28n, or 44 compact; 0 on a solo run). It refreshes from RunQueries.party_status() at
## Hud.refresh (ReplayPlayer.caught_up) and RunSession.party_changed; during the replay the frames follow the replayed
## HP and MANA events ([method update_hp], [method update_mana]).

## A frame asked for its member's Character window (a click; F3…F5 do the same).
signal character_requested(member_id: int)
## A frame asked for the orders menu on its member (a right click, a click on the chip).
signal orders_requested(member_id: int)

## Proposed: the header's height (13) plus its gap (2) and the frames' top padding (3): Δ = HEADER + PITCH × n.
const HEADER := 18
## Proposed: a regular frame's pitch (26 + 2).
const PITCH := 28
## Proposed: the compact block's height.
const COMPACT_HEIGHT := 44
## Proposed: the compact cells' pitch.
const CELL_PITCH := 76
## Proposed: the block's width.
const WIDTH := 224.0

var _ctx: DungeonContext = null
var _compact: bool = false
var _header: Label
var _key: KeyCap
var _orders: Label
var _frames: Array[PartyFrame] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header = MenuScreen.make_label("", &"MicroBoldLabel")
	add_child(_header)
	_key = KeyCap.new("O")
	add_child(_key)
	_orders = MenuScreen.make_label("ORDERS", &"MicroLabel")
	add_child(_orders)


## Binds the block to [param ctx]'s run (party_changed refreshes it).
func bind(ctx: DungeonContext) -> void:
	if _ctx != null and _ctx.run != null and _ctx.run.party_changed.is_connected(refresh):
		_ctx.run.party_changed.disconnect(refresh)
	_ctx = ctx
	if ctx != null and ctx.run != null:
		ctx.run.party_changed.connect(refresh)
	refresh()


## Proposed: the compact layout (the sidebar's height under 500).
func set_compact(compact: bool) -> void:
	if compact == _compact:
		return
	_compact = compact
	refresh()


## The height the rows under the block move down by: 0 on a solo run.
func block_height() -> int:
	if _frames.is_empty():
		return 0
	return COMPACT_HEIGHT if _compact else HEADER + PITCH * _frames.size()


## The frames shown, in slot order (tests).
func frames() -> Array[PartyFrame]:
	return _frames


## Rebuilds the frames from RunQueries.party_status().
func refresh() -> void:
	var statuses: Array[Dictionary] = []
	if _ctx != null and _ctx.queries != null and _ctx.run != null and _ctx.run.party != null:
		statuses = _ctx.queries.party_status()
	while _frames.size() > statuses.size():
		var gone: PartyFrame = _frames.pop_back()
		gone.queue_free()
	while _frames.size() < statuses.size():
		var frame := PartyFrame.new()
		frame.character_requested.connect(func(id: int) -> void: character_requested.emit(id))
		frame.orders_requested.connect(func(id: int) -> void: orders_requested.emit(id))
		add_child(frame)
		_frames.append(frame)
	visible = not statuses.is_empty()
	var living := 0
	var members := 0
	var has_pet := false
	for status: Dictionary in statuses:
		if bool(status.get("pet", false)):
			has_pet = true
			continue
		members += 1
		if bool(status.get("alive", false)):
			living += 1
	var slots := members
	if _ctx != null and _ctx.run != null and _ctx.run.game != null and _ctx.run.game.guild != null \
			and _ctx.run.profile != null:
		slots = maxi(slots, _ctx.run.game.guild.slots_for_level(_ctx.run.profile.level))
	# UI_DESIGN 24.5: the members over the slots, then the pet ("PARTY + PET" with a pet alone).
	if members == 0 and has_pet:
		_header.text = "PARTY + PET"
	else:
		_header.text = "PARTY %d/%d%s" % [living, slots, " + PET" if has_pet else ""]
	# UI_DESIGN 24.5: compact cells share the row, (224 − 4(k − 1)) / k wide when they would not fit at 72.
	var cell_width := minf(PartyFrame.CELL_SIZE.x, floorf((WIDTH - 4.0 * (statuses.size() - 1)) / maxf(1.0,
			float(statuses.size()))))
	var cell_pitch := minf(float(CELL_PITCH), cell_width + 4.0)
	MenuScreen.place(_header, Vector2(0.0, 0.0), Vector2(120.0, 13.0))
	var orders_width := _orders.get_minimum_size().x
	MenuScreen.place(_orders, Vector2(WIDTH - orders_width, 0.0), Vector2(orders_width, 13.0))
	var key_width := _key.get_minimum_size().x
	MenuScreen.place(_key, Vector2(WIDTH - orders_width - 4.0 - key_width, 0.0), Vector2(key_width, 13.0))
	for i: int in statuses.size():
		var frame := _frames[i]
		frame.compact = _compact
		frame.cell_width = cell_width
		var member := _ctx.run.party.member_by_id(int(statuses[i]["id"])) if _ctx.run.party != null else null
		frame.set_status(statuses[i], member)
		frame.position = Vector2(cell_pitch * i, 15.0) if _compact else Vector2(0.0, 15.0 + PITCH * i)
	size = Vector2(WIDTH, float(block_height()))


## The replayed HP of the member [param member_id] (Hud: the HP event at its beat).
func update_hp(member_id: int, current: float, maximum: float) -> void:
	for frame: PartyFrame in _frames:
		if frame.member_id == member_id:
			frame.set_hp(current, maximum)


## The replayed mana of the member [param member_id].
func update_mana(member_id: int, current: float, maximum: float) -> void:
	for frame: PartyFrame in _frames:
		if frame.member_id == member_id:
			frame.set_mana(current, maximum)


func _exit_tree() -> void:
	if _ctx != null and _ctx.run != null and _ctx.run.party_changed.is_connected(refresh):
		_ctx.run.party_changed.disconnect(refresh)
