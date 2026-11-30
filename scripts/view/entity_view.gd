class_name EntityView
extends Node2D
## One entity on the map, keyed by its stable run id (ARCHITECTURE §9; DECISIONS T6, P1, P4): the sprite or the player's
## PaperDoll, the condition auras and the tween API the replay drives in world space. The node's position is the cell it
## stands on; lunges, shakes and recoils move the %Model child, so the rest pose is always exact. The enemy HP bar and
## the status badges are drawn by EntityBars on the World-overlays layer from this view's displayed values (UI_DESIGN
## 2.4: the biome tint never touches them). Scene: scenes/world/entity_view.tscn.
##
## The view never decides a beat: every duration comes from the caller (the replay, M12), scaled for the animation
## speed and the fast-forward; optional duration arguments default to VisualTimings. One tween per channel (walk,
## motion, shake, drop, fade, flash, tint, each aura); the motion, shake and drop offsets add up on %Model and each
## returns to zero, so overlapping beats never leave the sprite off its cell. A walk that starts while another is
## running (or right after it) continues from where the view is, linearly, so continuous walking never stops at cell
## centres. Everything is drawn on whole canvas pixels (UI_DESIGN 2.1, 3.8): the walk tweens an exact position and the
## node stands on it rounded, the model offsets are rounded, and the aura is a 1:1 texture. What the view knows about
## its entity is copied at setup: the core disposes despawned entities.
##
## Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7): the look node's everyday material (flash_white)
## also draws the status tints by condition, the sneaking party's 50 % Bayer pattern and a rare pile's glint; a hit
## flashes in its element's colour; blinks and despawns fade by the dissolve's order ([method dither_fade]).
##
## Addition (milestone 21 step 1; DECISIONS MJ6; ARCHITECTURE §40.2; UI_DESIGN 33.2): world springs (UiSpring on the
## replay's clock: the hit-stop holds them, Fast runs them ×1.5, Instant turns them off). The recoil is a KNOCK along
## the blow (2 px: 0 2 1 0; a crit 3 px: 0 3 2 1 −1 −1 0; the hero its 1-px step) on the shake channel; a hit also
## knocks the HP bar EntityBars draws for the view (1 px, a crit 2: [method bar_offset]); a pile lifts while hovered
## (HOP, held 1 px). Each moves only the drawing (%Model, the bar), never the view's node or cell.
##
## Addition (milestone 21 step 5; DECISIONS MJ8; UI_DESIGN 33.6): a won bout's fighters cheer: [method cheer_hop]
## knocks the drawing 3 px up (KNOCK, on a channel of its own, so a recoil or a pile's lift never cuts it).

## Addition: the node moved (a walk step, a teleport, a snap). Emitted from inside the walk tween, so the camera that
## follows the hero updates in the same frame (CameraRig).
signal moved
## Addition: the displayed HP, conditions, visibility or life changed (EntityBars redraws).
signal display_changed

## Proposed: No outline.
const HIGHLIGHT_NONE := &""

## Proposed: The hovered entity's outline.
const HIGHLIGHT_HOVER := &"hover"

## Proposed: The aimed entity's outline while targeting.
const HIGHLIGHT_AIM := &"aim"

## Addition: draw order inside DungeonView's %Entities (features under corpses under piles under props under actors);
## the fog (z 10) covers them all.
const Z_FEATURE := 0
## Addition (UI_DESIGN 30.1): a found trap, on the floor under every corpse, pile, prop and creature (above the blood,
## which is its own layer under %Entities); no trap lies on a feature's cell.
const Z_TRAP := 0
const Z_CORPSE := 1
const Z_PILE := 2
const Z_PROP := 3
const Z_ACTOR := 4
const Z_HERO := 5
## Addition: the z of a view while it lunges or bumps, above its victim.
const Z_LUNGING := 6
## Addition (roadmap milestone 23; DECISIONS TM1; UI_DESIGN 35.1): a tall drawing's upper half draws this far above
## its own view (%Head's relative z): a creature's head (4 + 2) covers the hero (5) and any creature standing in the
## cell above, a corpse's (1 + 2) stays under them, and a lunging head (6 + 2) still stays under the fog (10).
const HEAD_Z := 2
## Addition: a walk starting within this many seconds of the previous one is part of a chain (LINEAR, no stop).
const CHAIN_GAP := 0.05
## Addition (UI_DESIGN 22.2; changed by milestone 20 step 5, DECISIONS JU13): the share of the hero's and the members'
## texels drawn while the party sneaks: a crisp 50 % Bayer pattern (flash_white.gdshader) in place of the old 60 %
## alpha.
const SNEAK_SHARE := 0.5
## Addition (milestone 20 step 5; UI_DESIGN 32.7 "Element colours for hit flashes"): a hit's flash by its element key
## (VisualFacts.element_key); every other hit flashes white.
const ELEMENT_FLASHES := {
	&"fire": Color("#FF8A3D"),
	&"cold": Color("#8FD3FF"),
	&"poison": Color("#8BE36B"),
	&"holy": Color("#F0CF7C"),
}
## Addition (milestone 20 step 5; UI_DESIGN 32.7 "status_tint"): the body's dithered tint by condition, highest
## priority first: [condition id, colour, grey, flickers]. One shows at a time.
const STATUS_TINTS: Array = [
	[&"cond.stunned", Color(0.7, 0.7, 0.7), true, false],
	[&"cond.petrified", Color(0.7, 0.7, 0.7), true, false],
	[&"cond.frozen", Color(0.56, 0.83, 1.0), false, false],
	[&"cond.burn", Color(1.0, 0.54, 0.24), false, true],
	[&"cond.poisoned", Color(0.55, 0.89, 0.42), false, false],
]
## Addition: the share of the body's texels a status tint takes (UI_DESIGN 32.7: 30 %, 5 of the 16 Bayer levels).
const STATUS_SHARE := 0.3
## Addition: the burn's flicker moves its pattern every this many seconds (held still by Reduce flashing).
const STATUS_FLICKER := 0.1
## Addition (milestone 21 step 1): the world springs' channels: the recoil (KNOCK, the model's shake offset), the HP
## bar's knock (KNOCK) and a pile's hover lift (HOP).
const RECOIL_CHANNEL := &"recoil"
const BAR_CHANNEL := &"bar_knock"
const LIFT_CHANNEL := &"pile_lift"
## Addition (milestone 21 step 5): a won bout's cheering hop (KNOCK up [constant CHEER_PIXELS] px: 0 3 2 1 −1 −1 0).
const CHEER_CHANNEL := &"cheer"
const CHEER_PIXELS := 3
## Addition: the bar's knock on a hit and on a crit, in pixels (UI_DESIGN 33.2 "Enemy bars over the map").
const BAR_KNOCK := 1
const BAR_KNOCK_CRIT := 2
## Addition: the status badges of UI_DESIGN 3.7 by condition id (Guarded shows the shield aura instead).
const BADGE_PATHS := {
	&"cond.burn": "res://assets/dcss/misc/brands/top_right/sticky_flame.png",
	&"cond.poisoned": "res://assets/dcss/misc/brands/top_right/poison_new.png",
	&"cond.weakened": "res://assets/dcss/misc/brands/top_right/drain.png",
	&"cond.enraged": "res://assets/dcss/misc/brands/top_right/might.png",
}
## Addition: at most this many status badges per entity.
const MAX_BADGES := 2
## Addition: the radius of the aura bubble drawn behind the sprite (the placeholder texture's disc, aura_image).
const AURA_RADIUS := 15.0
## Addition: the side of the placeholder aura texture (UI_DESIGN 11.3: 32×32), drawn over the tile.
const AURA_SIZE := 32
## Addition: the centre of the aura's disc in its texture: 1 px below the tile's centre, as the sprites stand.
const AURA_CENTER := Vector2(16.0, 17.0)
## Addition: the skin's Guard aura texture (UI_DESIGN 11.3: "an aura texture, else the tint"), drawn in its own colours
## centred on the tile when the file exists; the placeholder (aura_image) otherwise.
const AURA_SKIN_PATH := "res://ui/skin/guard_aura.png"
## Addition (UI_DESIGN 26.4): the halo under a champion's sprite (DCSS misc/halo.png).
const HALO_TEXTURE := preload("res://assets/dcss/misc/halo.png")
## Addition (milestone 22 step 3, the user's change of 2026-11-09): a boss's glow colour without a theme (a hellish
## crimson; BossRoom.AURA_COLOR). Amended 2026-11-14 (DECISIONS BL4): the halo on the floor is gone (the user disliked
## "the circle on the floor"); the boss's aura is its rising particles (BossKi, drawn by DungeonView), and its rim glow
## and light take its theme's colour ([member boss_aura_color]).
const BOSS_AURA_COLOR := BossRoom.AURA_COLOR
## Addition (DECISIONS CU32, CU69; amended by CU75): a pile of coins by its amount: [least amount, its `item/gold`
## drawing], ascending, every numbered drawing in turn.
const GOLD_PILES: Array = [
	[1, "res://assets/dcss/item/gold/gold_pile_1.png"],
	[2, "res://assets/dcss/item/gold/gold_pile_2.png"],
	[3, "res://assets/dcss/item/gold/gold_pile_3.png"],
	[4, "res://assets/dcss/item/gold/gold_pile_4.png"],
	[5, "res://assets/dcss/item/gold/gold_pile_5.png"],
	[7, "res://assets/dcss/item/gold/gold_pile_6.png"],
	[10, "res://assets/dcss/item/gold/gold_pile_7.png"],
	[15, "res://assets/dcss/item/gold/gold_pile_8.png"],
	[20, "res://assets/dcss/item/gold/gold_pile_9.png"],
	[30, "res://assets/dcss/item/gold/gold_pile_10.png"],
	[50, "res://assets/dcss/item/gold/gold_pile_16.png"],
	[100, "res://assets/dcss/item/gold/gold_pile_19.png"],
	[200, "res://assets/dcss/item/gold/gold_pile_23.png"],
]

const _FLASH_SHADER := preload("res://scripts/view/flash_white.gdshader")
const _DISSOLVE_SHADER := preload("res://scripts/view/fx/dither_dissolve.gdshader")

## Addition: the Reduce flashing setting (Settings.REDUCE_FLASHING, applied by DungeonView): a 1-px danger outline
## replaces the white hit flash, and cast pulses do not flash.
static var reduce_flashing: bool = false

static var _shared_timings: VisualTimings = null
# Milestone 20 step 5: the burn flicker's presentation RNG (unseeded; rule 3).
static var _fx_rng: RandomNumberGenerator = null
static var _badge_textures: Dictionary = {}
static var _aura_texture: Texture2D = null
static var _gold_textures: Dictionary = {}

## Proposed: The stable id of the entity shown (never reused in a run, T6).
var entity_id: int = 0

## Proposed: The cell the view shows the entity in; it changes when a move starts, so DungeonView.displayed_occupant
## agrees with the screen.
var cell: Vector2i = Vector2i.ZERO

## Addition: the durations the optional arguments default to (DungeonView passes the replay's resource).
var timings: VisualTimings = null
## Addition: the entity is the player (drawn as a PaperDoll, never hidden by the fog, followed by the camera).
## Changed (ARCHITECTURE §20.8): only the player, never a guild member.
var is_hero: bool = false
## Addition (ARCHITECTURE §20.8): drawn as a PaperDoll of its body and equipment: the hero and the guild members (P4).
var uses_doll: bool = false
## Addition (ARCHITECTURE §20.8): the entity is a guild member (its HP bar always shows, PartyMarks rings it).
var is_member: bool = false
## Addition: the entity has stats (it can show an HP bar).
var has_stats: bool = false
## Addition: the entity's faction (Enums.Faction).
var faction: int = Enums.Faction.NEUTRAL
## Addition: it blocks its cell while alive (G17).
var blocks: bool = false
## Addition: its interact kind (Enums.InteractKind).
var interact: int = Enums.InteractKind.NONE
## Addition: it moves by itself (template.can_move).
var can_move: bool = false
## Addition: alive on screen (false from the corpse beat or a vanishing death on).
var alive: bool = true
## Addition: shown as a corpse.
var is_corpse: bool = false
## Addition: the player has seen it (Entity.seen at setup, or shown in view since).
var seen: bool = false
## Addition: hidden by the fog of war now.
var fog_hidden: bool = false
## Addition (DECISIONS CH8; UI_DESIGN 26.4): a champion, drawn over its halo while alive.
var is_champion: bool = false
## Addition (milestone 22 step 3, DECISIONS LV15; ARCHITECTURE §41.6): a boss: its rim glows while alive, and
## DungeonView raises its aura's particles (BossKi; amended 2026-11-14, DECISIONS BL4: no halo on the floor).
var is_boss: bool = false
## Addition (DECISIONS BL4): the boss's aura colour (its theme's, BossRoom.aura_color): its particles, rim and light.
var boss_aura_color: Color = BOSS_AURA_COLOR

var _hp: float = 0.0
var _hp_max: float = 0.0
var _ghost_from: float = 0.0
var _ghost_start: float = -1000.0
var _conditions: Array[StringName] = []
var _badges: Array[Texture2D] = []
var _aura_count: Dictionary = {}
var _aura_alpha: Dictionary = {}
var _aura_tweens: Dictionary = {}
var _highlight: StringName = HIGHLIGHT_NONE
var _closed_texture: Texture2D = null
var _open_texture: Texture2D = null
var _opened: bool = false
var _base_z: int = Z_ACTOR
var _target_pos: Vector2 = Vector2.ZERO
# The exact position of the walk; the node stands on it rounded to whole pixels.
var _walk_pos: Vector2 = Vector2.ZERO
var _target_alpha: float = 1.0
var _walk_end: float = -1000.0
var _walk_linear: bool = false
var _setup_frame: int = -1
var _lunge_offset: Vector2 = Vector2.ZERO
var _shake_offset: Vector2 = Vector2.ZERO
var _drop_offset: Vector2 = Vector2.ZERO
# Milestone 21 step 1: a hovered pile's lift and the HP bar's knock (world springs), and whether it shows a pile.
var _lift_offset: Vector2 = Vector2.ZERO
var _bar_offset: Vector2 = Vector2.ZERO
# Milestone 21 step 5: a won bout's cheering hop (a world spring).
var _cheer_offset: Vector2 = Vector2.ZERO
var _is_pile: bool = false
var _walk_tween: Tween = null
var _motion_tween: Tween = null
var _shake_tween: Tween = null
var _drop_tween: Tween = null
var _fade_tween: Tween = null
var _flash_tween: Tween = null
var _tint_tween: Tween = null
# Addition (milestone 20 step 3): the chest lid's pop (its own channel).
var _open_tween: Tween = null
var _material: ShaderMaterial = null
# DECISIONS BL4: the boss's aura is on (a living boss; its particles are DungeonView's).
var _boss_aura_on: bool = false
# Addition: the dissolve's material, on the look node while it dissolves (null otherwise).
var _dissolve_material: ShaderMaterial = null
var _apex: _Pulse = null
# Milestone 20 step 5: the dithered fade running (1 out, -1 in, 0 none), the sneak pattern, the status tint shown
# (its condition id) and whether it flickers, the flicker's clock, the pile's glint.
var _dither: int = 0
var _sneaking: bool = false
var _status: StringName = &""
var _status_flickers: bool = false
var _flicker_left: float = 0.0
var _glint: float = -1.0

@onready var _model: Node2D = %Model
@onready var _body: Sprite2D = %Body
# Roadmap milestone 23 (DECISIONS TM1): the upper half of a tall drawing, a child of %Body 32 px up: it takes the
# body's material (flashes, outline, tints, sneak, glow, dissolve), its modulate (the corpse tint) and its visibility,
# and [constant HEAD_Z] over it. No texture for a one-cell drawing.
@onready var _head: Sprite2D = %Head
@onready var _doll: PaperDoll = %Doll
@onready var _auras: Node2D = %Auras


# The apex of one lunge: its own signal, so a lunge cut short releases only its own awaiter.
class _Pulse extends RefCounted:
	signal fired

	func fire() -> void:
		fired.emit()


func _ready() -> void:
	_auras.draw.connect(_draw_auras)
	_head.z_index = HEAD_Z
	set_process(_status_flickers)


func _exit_tree() -> void:
	# A view freed in the middle of a lunge still releases whoever awaits its apex.
	_release_apex()


func _process(delta: float) -> void:
	advance_status(delta)


## Addition (milestone 20 step 5; UI_DESIGN 32.7): the burn's flicker, [param delta] seconds on: its tint's pattern moves
## every [constant STATUS_FLICKER] seconds; Reduce flashing holds it still (its _process; tests step it). The process
## runs only while a tint flickers.
func advance_status(delta: float) -> void:
	if not _status_flickers or _material == null:
		set_process(false)
		return
	if reduce_flashing:
		_material.set_shader_parameter(&"status_shift", Vector2.ZERO)
		return
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = STATUS_FLICKER
		var rng := _presentation_rng()
		_material.set_shader_parameter(&"status_shift", Vector2(rng.randi_range(0, 3), rng.randi_range(0, 3)))


## Addition (UI_DESIGN 22.2; changed by milestone 20 step 5, DECISIONS JU13): draws the hero's or a member's sprite
## through a crisp 50 % Bayer pattern ([constant SNEAK_SHARE]) while the party sneaks ([param on]); other views, and
## its HP bar, ring and chips (other layers), stay as they are.
func set_sneaking(on: bool) -> void:
	var sneaking := on and (is_hero or is_member)
	if sneaking == _sneaking:
		return
	_sneaking = sneaking
	_ensure_material().set_shader_parameter(&"sneak", _sneaking)


## Addition (UI_DESIGN 22.2): the sprite's own opacity (its model's modulate: 1 since the sneak became a pattern).
func sprite_alpha() -> float:
	return _model.modulate.a if _model != null else 1.0


## Addition (milestone 20 step 5, tests): the share of the sprite's texels drawn: [constant SNEAK_SHARE] while it
## sneaks, else 1.
func sneak_share() -> float:
	return SNEAK_SHARE if _sneaking else 1.0


## Addition (milestone 20 step 5; UI_DESIGN 32.7): a hit's flash colour by its [param element] key: fire, cold,
## poison and holy in their colours ([constant ELEMENT_FLASHES]), white otherwise.
static func hit_flash_color(element: StringName) -> Color:
	return ELEMENT_FLASHES.get(element, Color.WHITE)


## Addition (milestone 20 step 5; UI_DESIGN 32.7): the status tint of the conditions [param ids]: the
## [constant STATUS_TINTS] row of the highest-priority one present ([] for none).
static func status_tint_of(ids: Array[StringName]) -> Array:
	for row: Array in STATUS_TINTS:
		if ids.has(row[0]):
			return row
	return []


## Addition (tests): the condition whose tint shows ([code]&""[/code] for none).
func status_tint() -> StringName:
	return _status


## Addition (milestone 20 step 5; DECISIONS JU13): a pile's glint: how far it has crossed the drawing (0 to 1), -1 for
## none. DungeonView sweeps the Rare-or-better piles (UiMotion.sweep_at).
func set_glint(sweep: float) -> void:
	if sweep == _glint:
		return
	_glint = sweep
	if _material == null and sweep < 0.0:
		return
	_ensure_material().set_shader_parameter(&"glint", sweep)


## Addition (tests): the pile's glint now (-1 for none).
func glint() -> float:
	return _glint


## Proposed: Builds the look of [param entity] (its template texture, or the PaperDoll of the hero's body and equipment,
## a pile's top item, a chest) and places the view; DungeonView.spawn_view calls it.
func setup(entity: Entity, at_cell: Vector2i, world_pos: Vector2) -> void:
	if timings == null:
		timings = default_timings()
	entity_id = entity.id if entity != null else 0
	_setup_frame = Engine.get_process_frames()
	cell = at_cell
	_target_pos = world_pos
	_walk_pos = world_pos
	position = world_pos.round()
	if entity == null:
		return
	is_hero = entity.member_uid.is_empty() and (entity.body != null or (entity.kind != null
			and entity.kind.kind_tag == &"player"))
	uses_doll = is_hero or entity.body != null
	is_member = not entity.member_uid.is_empty()
	has_stats = entity.stats != null
	faction = entity.faction
	blocks = entity.blocks_movement
	interact = entity.interact
	can_move = entity.can_move
	seen = entity.seen or is_hero
	alive = entity.life == Enums.LifeState.ALIVE
	is_corpse = entity.life == Enums.LifeState.CORPSE
	is_champion = entity.is_champion()
	is_boss = entity.is_boss()
	if entity.template != null:
		_closed_texture = entity.template.texture
		_open_texture = entity.template.open_texture
	# DECISIONS CU10: a champion wears its named form's drawing.
	if is_champion and entity.champion.look() != null:
		_closed_texture = entity.champion.look()
	# Milestone 22 step 3 (DECISIONS LV15): so does a boss.
	if is_boss and entity.boss.look() != null:
		_closed_texture = entity.boss.look()
	if is_boss:
		boss_aura_color = entity.boss.aura_color()
	_set_boss_look(is_boss and alive)
	# DECISIONS EN2, UI_DESIGN 25.3: a used fountain or altar keeps its used look when its view is built again.
	if entity.encounter != null and entity.encounter.used:
		_opened = true
	if has_stats and entity.stats.hp != null:
		_hp = entity.stats.hp.current
		_hp_max = entity.stats.hp.maximum()
		_ghost_from = _hp
	_base_z = _z_for(entity)
	z_index = _base_z
	refresh_look(entity)
	if is_corpse:
		_apply_corpse_tint(1.0)
	set_conditions(condition_ids_of(entity))
	set_auras(aura_tags_of(entity))
	if (is_champion or is_boss) and _auras != null:
		_auras.queue_redraw()


## Addition (DECISIONS CU30): replaces the drawing the view shows for its entity (a biome's stairs or exit drawing,
## DungeonView.biome_look); an open look, a pile and a paperdoll still take precedence as in [method refresh_look].
func set_base_look(texture: Texture2D) -> void:
	if texture == null or uses_doll or _body == null:
		return
	var pile := _shows_pile()
	_closed_texture = texture
	if _body.texture != texture and not (_opened and _open_texture != null) and not pile:
		_body.texture = texture


## Addition (tests): the drawing the view shows (its body's; null for a paperdoll).
func shown_texture() -> Texture2D:
	return null if uses_doll or _body == null else _body.texture


## Addition (roadmap milestone 23; DECISIONS TM1; UI_DESIGN 35.1): draws [param look] in place of the one-cell drawing
## setup chose: its lower half on the view's cell (the closed look a pile or an open lid still yields to, as in
## [method set_base_look]) and its upper half over the cell above, [constant HEAD_Z] above the body so it covers what
## stands there. DungeonView.spawn_view calls it with TallLook.of; null (or a paperdoll) changes nothing.
func set_tall_look(look: TallLook) -> void:
	if look == null or uses_doll or _body == null or _head == null:
		return
	var pile := _shows_pile()
	_closed_texture = look.bottom
	_head.texture = look.top
	if _body.texture != look.bottom and not (_opened and _open_texture != null) and not pile:
		_body.texture = look.bottom


## Addition (roadmap milestone 23, tests): the upper half the view draws over the cell above, or null.
func head_texture() -> Texture2D:
	return null if uses_doll or _head == null else _head.texture


## Proposed: Rebuilds the look after a change the events do not carry (the hero's equipment, a pile's contents), at
## reconciliation.
func refresh_look(entity: Entity) -> void:
	if entity == null:
		return
	if uses_doll:
		_body.visible = false
		_doll.visible = true
		_doll.set_from_entity(entity)
		return
	_doll.visible = false
	_body.visible = true
	# Milestone 21 step 1: whether the view shows a pile (its hover lifts it), as its contents say now.
	_is_pile = not entity.pile.is_empty() and not entity.blocks_movement and entity.stats == null
	var tex := _closed_texture
	if not entity.pile.is_empty():
		tex = pile_texture(entity)
	elif _opened and _open_texture != null:
		tex = _open_texture
	if _body.texture != tex:
		_body.texture = tex


## Tweens the view to [param target] over [param duration] (one step of a move wave; the replay passes the scaled
## duration). SINE in-out for an isolated move; LINEAR when [param linear] (a chained move: a held key, run, travel)
## or when the previous walk is still running or ended under CHAIN_GAP ago, so walking never stops at cell centres.
## The tween runs on the exact position (walk_position) and the node stands on it rounded to whole pixels, like the
## camera, so the followed hero stays exactly on its anchor and walkers step on the world's pixel grid (UI_DESIGN 3.8).
func walk_to(target: Vector2, duration: float, linear: bool = false) -> void:
	cell = DungeonView.cell_of(target)
	_target_pos = target
	var running := _walk_tween != null and _walk_tween.is_valid() and _walk_tween.is_running()
	var chained := linear or running or UiMotion.now() - _walk_end < CHAIN_GAP
	_walk_linear = chained
	_kill(_walk_tween)
	_walk_tween = null
	if duration <= 0.0 or not is_inside_tree():
		_apply_walk(target)
		_walk_end = UiMotion.now()
		return
	_walk_tween = create_tween()
	_walk_tween.tween_method(_apply_walk, _walk_pos, target, duration) \
			.set_trans(Tween.TRANS_LINEAR if chained else Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_walk_tween.tween_callback(_on_walk_done)


## Lunges the model [param distance] px toward [param target] over [param duration], then returns over [param
## return_duration]; the returned signal fires at the apex, where the impacts play (UI_DESIGN 8.2). [param distance]
## is the length along the step's direction (VisualTimings.lunge_length: 11 px orthogonally, 8 and 8 diagonally), on
## whole pixels. The signal never fires inside this call; it fires early when the lunge is cut short (another lunge, a
## snap, the view freed), so an await on it always resumes.
func lunge_toward(target: Vector2, duration: float, return_duration: float = 0.08, distance: float = 11.0) -> Signal:
	_release_apex()
	var pulse := _Pulse.new()
	_apex = pulse
	var out := _offset_toward(target, distance)
	_kill(_motion_tween)
	z_index = Z_LUNGING
	if not is_inside_tree():
		_set_lunge(Vector2.ZERO)
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and not tree.process_frame.is_connected(_release_apex):
			tree.process_frame.connect(_release_apex, CONNECT_ONE_SHOT)
		return pulse.fired
	_motion_tween = create_tween()
	_motion_tween.tween_method(_set_lunge, _lunge_offset, out, maxf(duration, 0.0)).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	_motion_tween.tween_callback(_release_apex)
	_motion_tween.tween_method(_set_lunge, out, Vector2.ZERO, maxf(return_duration, 0.0)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion_tween.tween_callback(_on_motion_done)
	return pulse.fired


## Proposed: The interaction bump of a LUNGE tagged VisualEvent.BUMP_TAG (chest, stash chest): out and back, no impact.
func bump_toward(target: Vector2, out_duration: float, back_duration: float, distance: float = 6.0) -> void:
	var out := _offset_toward(target, distance)
	_kill(_motion_tween)
	if not is_inside_tree():
		_set_lunge(Vector2.ZERO)
		return
	z_index = Z_LUNGING
	_motion_tween = create_tween()
	_motion_tween.tween_method(_set_lunge, _lunge_offset, out, maxf(out_duration, 0.0)).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
	_motion_tween.tween_method(_set_lunge, out, Vector2.ZERO, maxf(back_duration, 0.0)).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_IN)
	_motion_tween.tween_callback(_on_motion_done)


## Moves the view at once (the blink's fades are fade_out and fade_in).
func teleport_to(target: Vector2) -> void:
	_kill(_walk_tween)
	_walk_tween = null
	cell = DungeonView.cell_of(target)
	_target_pos = target
	_apply_walk(target)


## The hit shake: the fixed pattern of VisualTimings scaled to [param strength] px along [param direction] (no RNG, T4);
## the rest pose stays (0, 0). A strength reaching the crit pattern's first offset (3 px) plays the crit pattern; no
## direction shakes horizontally. [param step_seconds] is the time of one step (default VisualTimings.shake_step).
func shake(strength: float, direction: Vector2 = Vector2.ZERO, step_seconds: float = -1.0) -> void:
	var t := _timings()
	var pattern := t.shake_offsets
	if not t.crit_shake_offsets.is_empty() and strength >= t.crit_shake_offsets[0] - 0.01:
		pattern = t.crit_shake_offsets
	if pattern.is_empty() or strength <= 0.0:
		return
	var scale_by := strength / pattern[0] if pattern[0] != 0.0 else 1.0
	var axis := direction.normalized() if direction != Vector2.ZERO else Vector2.RIGHT
	var step_time := step_seconds if step_seconds >= 0.0 else t.shake_step
	_kill(_shake_tween)
	# Milestone 21 step 1: the shake takes the channel from a running recoil spring.
	var recoiling := UiSpring.find(self, RECOIL_CHANNEL)
	if recoiling != null:
		recoiling.settle()
	if not is_inside_tree() or step_time <= 0.0:
		_set_shake(Vector2.ZERO)
		return
	_shake_tween = create_tween()
	for value: float in pattern:
		_shake_tween.tween_callback(_set_shake.bind((axis * value * scale_by).round()))
		_shake_tween.tween_interval(step_time)
	_shake_tween.tween_callback(_set_shake.bind(Vector2.ZERO))


## The hit flash: [param color] through the flash_white shader (amount 1 to 0), or a 1-px danger outline with Reduce
## flashing, over [param duration] (default VisualTimings.hit_flash).
func flash(color: Color, duration: float = -1.0) -> void:
	var seconds := duration if duration >= 0.0 else _timings().hit_flash
	var mat := _ensure_material()
	_kill(_flash_tween)
	if reduce_flashing:
		mat.set_shader_parameter(&"amount", 0.0)
		mat.set_shader_parameter(&"outline_color", UiPalette.DANGER)
		if not is_inside_tree():
			_restore_outline()
			return
		_flash_tween = create_tween()
		_flash_tween.tween_interval(seconds)
		_flash_tween.tween_callback(_restore_outline)
		return
	mat.set_shader_parameter(&"flash_color", color)
	if not is_inside_tree():
		mat.set_shader_parameter(&"amount", 0.0)
		return
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, maxf(seconds, 0.001)).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)


## Proposed: The cast pulse: a 2-px recoil away from [param away_from] and a 40 % flash of [param color] (UI_DESIGN
## 8.2), out over [param duration] and back over as long.
func cast_pulse(away_from: Vector2, color: Color, duration: float) -> void:
	var t := _timings()
	var away := position - away_from
	var out := Vector2(signf(away.x), signf(away.y)) * t.cast_recoil
	_kill(_motion_tween)
	if is_inside_tree():
		_motion_tween = create_tween()
		_motion_tween.tween_method(_set_lunge, _lunge_offset, out, maxf(duration, 0.0)).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)
		_motion_tween.tween_method(_set_lunge, out, Vector2.ZERO, maxf(duration, 0.0)).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
		_motion_tween.tween_callback(_on_motion_done)
	if reduce_flashing:
		return
	var mat := _ensure_material()
	mat.set_shader_parameter(&"flash_color", color)
	_kill(_flash_tween)
	if not is_inside_tree():
		return
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash_amount, t.cast_flash_alpha, 0.0, maxf(duration * 2.0, 0.001)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Addition (DECISIONS JU9; ARCHITECTURE §39.4; UI_DESIGN 32.4): the recoil of a hit from [param from] (the attacker's
## world position): the model is pushed away from the blow (VisualTimings.recoil_distance, recoil_crit on a
## [param crit], recoil_hero for the hero, crit or not) and springs back, on whole pixels. It replaces the hit shake on
## that body and shares its channel. **Changed** (milestone 21 step 1; DECISIONS MJ6; UI_DESIGN 33.2): a KNOCK world
## spring kicked along the blow (2 px: 0 2 1 0; a crit's 3 px: 0 3 2 1 −1 −1 0; the hero's 1 px: 0 1 1 0) in place of
## the out and back tweens; a second blow adds to a running recoil. The view's HP bar knocks with it (1 px, a crit 2).
## [param out_duration] and [param back_duration] (the replay's, scaled by the speed) only tell whether it plays: none
## when both are 0 or outside the tree; the world clock gives the pace (UiSpring.world_rate).
func recoil(from: Vector2, crit: bool, out_duration: float = -1.0, back_duration: float = -1.0) -> void:
	var t := _timings()
	var distance := t.recoil_hero if is_hero else (t.recoil_crit if crit else t.recoil_distance)
	var away := position - from
	var s := Vector2(signf(away.x), signf(away.y))
	_kill(_shake_tween)
	_shake_tween = null
	if s == Vector2.ZERO or distance <= 0.0:
		return
	var out_time := out_duration if out_duration >= 0.0 else t.recoil_out
	var back_time := back_duration if back_duration >= 0.0 else t.recoil_back
	if not is_inside_tree() or out_time + back_time <= 0.0:
		_recoil_spring().settle()
		_set_shake(Vector2.ZERO)
		return
	_recoil_spring().kick(s.normalized() * UiSpring.knock_kick(maxi(1, roundi(distance))))
	_bar_spring().kick(Vector2(0.0, UiSpring.knock_kick(BAR_KNOCK_CRIT if crit else BAR_KNOCK)))


## Addition (milestone 21 step 1; UI_DESIGN 33.2 "Enemy bars over the map"): the HP bar's drawn knock now (EntityBars
## draws the bar this far from its place; zero at rest).
func bar_offset() -> Vector2:
	return _bar_offset


## Addition (milestone 21 step 1): whether a world spring of the view moves now (the recoil, the bar's knock, a pile's
## lift).
func has_live_spring() -> bool:
	for channel: StringName in [RECOIL_CHANNEL, BAR_CHANNEL, LIFT_CHANNEL, CHEER_CHANNEL]:
		var spring := UiSpring.find(self, channel)
		if spring != null and spring.is_live():
			return true
	return false


## Addition (milestone 21 step 1; UI_DESIGN 33.2 "Piles hovered on the map"): a pile's drawing lifts (HOP: 0 −1 −2 −2
## −1, held at −1) while [param on] and drops back after (CursorHints' hover outline drives it through
## [method set_highlight]); anything that is not a pile stays.
func lift_pile(on: bool) -> void:
	if not _is_pile and not (on == false and _lift_offset != Vector2.ZERO):
		return
	var spring := UiSpring.of(self, LIFT_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_WORLD, _set_lift)
	if on:
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
	else:
		spring.set_target(Vector2.ZERO)


## Addition (tests): the pile's drawn lift now (zero at rest).
func lift_offset() -> Vector2:
	return _lift_offset


## Addition (milestone 21 step 5; DECISIONS MJ8; UI_DESIGN 33.6): a won bout's fighter cheers: its drawing hops
## [constant CHEER_PIXELS] px up with KNOCK (0 3 2 1 −1 −1 0), a world spring (the hit-stop holds it; none at the
## Instant speed). A second hop adds to one running. BoutFanfare calls it twice for each living fighter.
func cheer_hop() -> void:
	if not is_inside_tree():
		return
	var spring := UiSpring.of(self, CHEER_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_WORLD, _set_cheer)
	spring.kick(Vector2(0.0, -UiSpring.knock_kick(CHEER_PIXELS)))


## Addition (tests): the cheering hop's drawn offset now (zero at rest).
func cheer_offset() -> Vector2:
	return _cheer_offset


## Addition (milestone 21 step 1): whether the view shows a pile of items (its hover lifts it).
func is_pile() -> bool:
	return _is_pile


func _recoil_spring() -> UiSpring:
	return UiSpring.of(self, RECOIL_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_WORLD, _set_shake)


func _bar_spring() -> UiSpring:
	return UiSpring.of(self, BAR_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_WORLD, _set_bar)


func _set_bar(offset_px: Vector2) -> void:
	_bar_offset = offset_px
	display_changed.emit()


func _set_lift(offset_px: Vector2) -> void:
	_lift_offset = offset_px
	_apply_model_offset()


func _set_cheer(offset_px: Vector2) -> void:
	_cheer_offset = offset_px
	_apply_model_offset()


# Settles the world springs at once (a skip, a snap, a tick's shake taking the channel).
func _settle_springs() -> void:
	for channel: StringName in [RECOIL_CHANNEL, BAR_CHANNEL]:
		var spring := UiSpring.find(self, channel)
		if spring != null:
			spring.settle()


## Addition (DECISIONS JU9): the kill's flash: the body all white for [param duration] (default
## VisualTimings.kill_flash), then its colours; with Reduce flashing a 1-px danger outline for as long instead.
func kill_flash(duration: float = -1.0) -> void:
	var seconds := duration if duration >= 0.0 else _timings().kill_flash
	var mat := _ensure_material()
	_kill(_flash_tween)
	_flash_tween = null
	if seconds <= 0.0 or not is_inside_tree():
		_set_flash_amount(0.0)
		_restore_outline()
		return
	if reduce_flashing:
		mat.set_shader_parameter(&"amount", 0.0)
		mat.set_shader_parameter(&"outline_color", UiPalette.DANGER)
	else:
		mat.set_shader_parameter(&"flash_color", Color.WHITE)
		mat.set_shader_parameter(&"amount", 1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(seconds)
	_flash_tween.tween_callback(_end_kill_flash)


## Addition (DECISIONS JU9, JU13; ARCHITECTURE §39.4): a vanishing death: after [param delay] (the kill flash), the
## body dissolves in the 4×4 Bayer order over [param duration] (dither_dissolve.gdshader on the look node), then the
## view is transparent. It stops counting as alive and as shown at once (displayed_occupant), as a fade-out would; it
## takes the fade's channel, so a skip (finish_effects) ends it.
func dissolve(duration: float = -1.0, delay: float = 0.0) -> void:
	var seconds := duration if duration >= 0.0 else _timings().dissolve
	_stop_dither()
	_target_alpha = 0.0
	alive = false
	set_highlight(HIGHLIGHT_NONE)
	_kill(_fade_tween)
	_fade_tween = null
	if seconds <= 0.0 or not is_inside_tree():
		_on_dissolved()
		return
	_fade_tween = create_tween()
	if delay > 0.0:
		_fade_tween.tween_interval(delay)
	_fade_tween.tween_callback(_begin_dissolve)
	_fade_tween.tween_method(_set_dissolve, 0.0, 1.0, seconds).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_fade_tween.tween_callback(_on_dissolved)
	display_changed.emit()


## Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7 "dither_dissolve": deaths, despawns, blinks,
## stairs): a fade by the dissolve's Bayer order instead of alpha, over [param duration]: [param out] the body's
## pixels go (a blink's start, a despawn), else they come back (a blink's landing), the last two levels through the
## `void` edge. Like [method fade_out] and [method fade_in] it sets the alpha the view rests at (0 out, 1 in) and takes
## the fade's channel, so a skip ends it ([method finish_effects]); unlike [method dissolve] the view stays alive and
## gets its own material back at the end.
func dither_fade(out: bool, duration: float) -> void:
	_stop_dither()
	_kill(_fade_tween)
	_fade_tween = null
	_target_alpha = 0.0 if out else 1.0
	if duration <= 0.0 or not is_inside_tree():
		_end_dither(out)
		return
	_begin_dissolve()
	_dither = 1 if out else -1
	var from_progress := 0.0 if out else 1.0
	_set_dissolve(from_progress)
	if not fog_hidden:
		modulate.a = 1.0
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_dissolve, from_progress, 1.0 - from_progress, duration) \
			.set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_IN_OUT)
	_fade_tween.tween_callback(_end_dither.bind(out))
	display_changed.emit()


## Addition (tests): whether a dithered fade runs ([method dither_fade]): 1 out, -1 in, 0 none.
func dither_state() -> int:
	return _dither


## Addition (UI_DESIGN 32.4 "stairs_down"): going down the stairs, the model sinks [param depth] px (QUAD in) while it
## dissolves, over [param duration] (defaults: VisualTimings.stairs_sink_depth and stairs_sink).
func sink_away(depth: float = -1.0, duration: float = -1.0) -> void:
	var t := _timings()
	var px := depth if depth >= 0.0 else t.stairs_sink_depth
	var seconds := duration if duration >= 0.0 else t.stairs_sink
	_kill(_drop_tween)
	_drop_tween = null
	if seconds <= 0.0 or not is_inside_tree():
		_set_drop(Vector2(0.0, px))
	else:
		_drop_tween = create_tween()
		_drop_tween.tween_method(_set_drop, _drop_offset, Vector2(0.0, px), seconds).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN)
	dissolve(seconds)


## Addition (DECISIONS JU9; UI_DESIGN 32.4): the motion of an opening, after [method set_open]: a chest's lid pops (the
## open and closed drawings alternate once over [param chest_seconds], default VisualTimings.chest_pop, ending open);
## a champion's door shakes VisualTimings.door_shake px sideways over [param door_seconds] (default door_shake_time);
## anything else only swaps.
func play_open(chest_seconds: float = -1.0, door_seconds: float = -1.0) -> void:
	var t := _timings()
	if not is_inside_tree():
		return
	if interact == Enums.InteractKind.CHEST and _open_texture != null and not uses_doll:
		var seconds := chest_seconds if chest_seconds >= 0.0 else t.chest_pop
		_kill(_open_tween)
		_open_tween = null
		if seconds <= 0.0:
			return
		_open_tween = create_tween()
		_open_tween.tween_interval(seconds / 3.0)
		_open_tween.tween_callback(_show_lid.bind(false))
		_open_tween.tween_interval(seconds / 3.0)
		_open_tween.tween_callback(_show_lid.bind(true))
		_open_tween.tween_interval(seconds / 3.0)
		_open_tween.tween_callback(_on_open_done)
	elif interact == Enums.InteractKind.CHAMPION_DOOR:
		var seconds := door_seconds if door_seconds >= 0.0 else t.door_shake_time
		var px := t.door_shake
		_kill(_shake_tween)
		_shake_tween = null
		if seconds <= 0.0 or px <= 0.0:
			_set_shake(Vector2.ZERO)
			return
		_shake_tween = create_tween()
		for value: float in [px, -px, px, 0.0]:
			_shake_tween.tween_callback(_set_shake.bind(Vector2(value, 0.0)))
			_shake_tween.tween_interval(seconds / 4.0)
		_shake_tween.tween_callback(_set_shake.bind(Vector2.ZERO))


## Addition (tests): whether the view dissolves now, or has dissolved.
func is_dissolving() -> bool:
	return _dissolve_material != null


## Addition (tests): how far the dissolve is (0 whole, 1 gone; 0 without one).
func dissolve_progress() -> float:
	if _dissolve_material == null:
		return 0.0
	var value: Variant = _dissolve_material.get_shader_parameter(&"progress")
	return float(value) if value != null else 0.0


## Addition (tests): the white amount of the flash material now (0 without one). Bug fix (milestone 20 step 8): a
## material whose amount was never set reads null (the shader's default, 0), which float() refused.
func flash_amount() -> float:
	if _material == null:
		return 0.0
	var value: Variant = _material.get_shader_parameter(&"amount")
	return float(value) if value != null else 0.0


## Addition (tests): the outline colour of the flash material now (transparent without one, or when never set).
func outline_color() -> Color:
	if _material == null:
		return Color(0.0, 0.0, 0.0, 0.0)
	var value: Variant = _material.get_shader_parameter(&"outline_color")
	if value is Color:
		return value
	return Color(0.0, 0.0, 0.0, 0.0)


## Tints the body sprite to the corpse grey and moves it to the corpse layer; auras are never tinted (UI_DESIGN 8.2).
## [param duration]: the tint (default VisualTimings.corpse_tint).
func become_corpse(duration: float = -1.0) -> void:
	alive = false
	is_corpse = true
	_apply_status_tint()
	if (is_champion or is_boss) and _auras != null:
		_auras.queue_redraw()
	# Milestone 22 step 3: a fallen boss loses its aura and its glow.
	if is_boss:
		_set_boss_look(false)
	_base_z = Z_CORPSE
	if not _is_moving_model():
		z_index = Z_CORPSE
	set_highlight(HIGHLIGHT_NONE)
	var seconds := duration if duration >= 0.0 else _timings().corpse_tint
	_kill(_tint_tween)
	if seconds <= 0.0 or not is_inside_tree():
		_apply_corpse_tint(1.0)
	else:
		_tint_tween = create_tween()
		_tint_tween.tween_method(_apply_corpse_tint, 0.0, 1.0, seconds).set_trans(Tween.TRANS_LINEAR) \
				.set_ease(Tween.EASE_IN_OUT)
	display_changed.emit()


## Fades the whole view out over [param duration] (a vanishing death, a despawn, leaving the field of view),
## multiplying the current alpha.
func fade_out(duration: float) -> void:
	_stop_dither()
	_target_alpha = 0.0
	_fade_alpha_to(0.0, duration, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)


## Proposed: Fades the view in, dropping [param drop] px into place (a spawn: 2 px; entering the field of view: 0).
## It starts from transparent unless a fade is running (then from where it is). It never unhides a view the fog hides
## (a spawn out of view fades in unseen).
func fade_in(duration: float, drop: float = 0.0) -> void:
	_stop_dither()
	_target_alpha = 1.0
	var fading := _fade_tween != null and _fade_tween.is_valid() and _fade_tween.is_running()
	if not fading:
		modulate.a = 0.0
	_fade_alpha_to(1.0, duration, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_kill(_drop_tween)
	if drop > 0.0 and duration > 0.0 and is_inside_tree():
		_set_drop(Vector2(0.0, -drop))
		_drop_tween = create_tween()
		_drop_tween.tween_method(_set_drop, Vector2(0.0, -drop), Vector2.ZERO, duration).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_OUT)
	else:
		_set_drop(Vector2.ZERO)


## The HP the screen shows (the replayed HP beat); EntityBars draws the bar and its loss ghost from it: a loss leaves a
## white ghost that holds bar_ghost_hold and drains over bar_ghost_drain; a gain shows at once.
func set_displayed_hp(current: float, maximum: float) -> void:
	if current == _hp and maximum == _hp_max:
		return
	var now := UiMotion.now()
	if current < _hp:
		_ghost_from = maxf(ghost_value(now), _hp)
		_ghost_start = now
	else:
		_ghost_from = current
		_ghost_start = -1000.0
	_hp = current
	_hp_max = maximum
	display_changed.emit()


## Proposed: The displayed (current, maximum) HP.
func displayed_hp() -> Vector2:
	return Vector2(_hp, _hp_max)


## Addition: the HP the loss ghost reaches to at engine time [param now] (UiMotion.now()): the HP before the last loss
## while it holds, draining to the current HP (QUAD out); the current HP when no ghost shows.
func ghost_value(now: float) -> float:
	var t := _timings()
	var since := now - _ghost_start
	if _ghost_start < -999.0 or _ghost_from <= _hp:
		return _hp
	if since <= t.bar_ghost_hold:
		return _ghost_from
	var drain := maxf(t.bar_ghost_drain, 0.001)
	var progress := (since - t.bar_ghost_hold) / drain
	if progress >= 1.0:
		return _hp
	var eased := float(Tween.interpolate_value(0.0, 1.0, progress, 1.0, Tween.TRANS_QUAD, Tween.EASE_OUT))
	return lerpf(_ghost_from, _hp, eased)


## Addition: whether the loss ghost is still showing at [param now].
func has_ghost(now: float) -> bool:
	return ghost_value(now) > _hp


## Shows or hides the persistent aura [param tag] (ATTACH / DETACH, e.g. the Guard shield), fading over [param
## duration] (default VisualTimings.aura_fade). Attaches are counted per tag, so two conditions sharing an aura keep it
## until both detach (Unity E14).
func set_attachment(tag: StringName, on: bool, duration: float = -1.0) -> void:
	var count: int = _aura_count.get(tag, 0)
	count = count + 1 if on else maxi(0, count - 1)
	_aura_count[tag] = count
	_fade_aura(tag, 1.0 if count > 0 else 0.0, duration)


## Addition: exactly the auras [param tags] (reconciliation): one attach each, the others faded out.
func set_auras(tags: Array[StringName], duration: float = 0.0) -> void:
	for tag: StringName in _aura_count.keys():
		if not tags.has(tag):
			_aura_count[tag] = 0
			_fade_aura(tag, 0.0, duration)
	for tag: StringName in tags:
		if int(_aura_count.get(tag, 0)) <= 0:
			_aura_count[tag] = 1
			_fade_aura(tag, 1.0, duration)


## Addition: the auras shown (attached), in no particular order.
func aura_tags() -> Array[StringName]:
	var out: Array[StringName] = []
	for tag: StringName in _aura_count.keys():
		if int(_aura_count[tag]) > 0:
			out.append(tag)
	return out


## Proposed: The condition ids whose status badges EntityBars draws (a replayed CONDITIONS beat), newest first.
func set_conditions(ids: Array[StringName]) -> void:
	if ids == _conditions:
		return
	_conditions = ids.duplicate()
	_badges.clear()
	for id: StringName in _conditions:
		var badge := badge_texture(id)
		if badge != null:
			_badges.append(badge)
			if _badges.size() >= MAX_BADGES:
				break
	_apply_status_tint()
	display_changed.emit()


# Milestone 20 step 5 (UI_DESIGN 32.7): the body's dithered tint for its highest-priority tinting condition; the burn
# flickers (the process moves its pattern).
func _apply_status_tint() -> void:
	# A corpse wears no tint (its last conditions may linger in the list).
	var row := status_tint_of(_conditions) if alive and not is_corpse else []
	var id: StringName = row[0] if not row.is_empty() else &""
	if id == _status:
		return
	_status = id
	_status_flickers = not row.is_empty() and bool(row[3])
	if row.is_empty() and _material == null:
		set_process(false)
		return
	var mat := _ensure_material()
	mat.set_shader_parameter(&"status_share", STATUS_SHARE if not row.is_empty() else 0.0)
	if not row.is_empty():
		mat.set_shader_parameter(&"status_color", row[1])
		mat.set_shader_parameter(&"status_grey", bool(row[2]))
	mat.set_shader_parameter(&"status_shift", Vector2.ZERO)
	_flicker_left = 0.0
	set_process(_status_flickers and is_inside_tree())


## Proposed: The displayed condition ids.
func condition_ids() -> Array[StringName]:
	return _conditions.duplicate()


## Addition: the status badges to draw (at most two), in display order.
func badges() -> Array[Texture2D]:
	return _badges


## Proposed: Swaps a chest to its opened sprite (OPEN).
func set_open(opened: bool) -> void:
	_opened = opened
	if uses_doll or _body == null:
		return
	var tex := _open_texture if opened and _open_texture != null else _closed_texture
	if tex != null and _body.texture != tex and not _shows_pile():
		_body.texture = tex


## Hides the view on a cell out of the field of view (corpses and features stay drawn once explored, ARCHITECTURE
## §7.11). The core's rule (RunQueries): only living things that move or fight are hidden out of view; corpses, piles,
## chests, the stash, pillars and the stairs stay drawn once seen. The hero is never hidden. The change fades over
## [param duration] (default VisualTimings.view_fade: UI_DESIGN 8.1 step 5, 0.12 s), except in the frame the view was
## set up (a spawn out of view hides at once). Showing a view that a fade left transparent makes it opaque again.
func set_hidden_by_fog(fogged: bool, duration: float = -1.0) -> void:
	var hide_it := fogged and not is_hero and not (seen and is_remembered())
	if not fogged:
		seen = true
	if hide_it == fog_hidden:
		return
	fog_hidden = hide_it
	var seconds := duration if duration >= 0.0 else _timings().view_fade
	if Engine.get_process_frames() == _setup_frame or not is_inside_tree():
		seconds = 0.0
	_kill(_fade_tween)
	_fade_tween = null
	_stop_dither()
	if hide_it:
		if seconds <= 0.0:
			_finish_hide()
		else:
			_fade_tween = create_tween()
			_fade_tween.tween_property(self, ^"modulate:a", 0.0, seconds).set_trans(Tween.TRANS_LINEAR) \
					.set_ease(Tween.EASE_IN_OUT)
			_fade_tween.tween_callback(_finish_hide)
	else:
		visible = true
		if _target_alpha <= 0.0 and alive:
			_target_alpha = 1.0
		if seconds <= 0.0:
			modulate.a = _target_alpha
		else:
			modulate.a = 0.0
			_fade_alpha_to(_target_alpha, seconds, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)
	display_changed.emit()


## Addition: whether it stays drawn out of view once seen (RunQueries' rule: not a living thing that moves or fights).
func is_remembered() -> bool:
	return not (alive and (can_move or has_stats))


## Proposed: The outline: HIGHLIGHT_NONE, HIGHLIGHT_HOVER or HIGHLIGHT_AIM (a 1-px silhouette outline in text or
## accent). The hero's PaperDoll draws one composited texture, so its outline traces the silhouette too (when the
## doll draws its layers one by one, because their pixels cannot be read, the hero gets none).
func set_highlight(kind: StringName) -> void:
	if kind == _highlight:
		return
	_highlight = kind
	# Milestone 21 step 1 (UI_DESIGN 33.2): a hovered pile lifts.
	lift_pile(kind == HIGHLIGHT_HOVER)
	if _material == null and kind == HIGHLIGHT_NONE:
		return
	_restore_outline()


## Addition: the outline shown.
func highlight() -> StringName:
	return _highlight


## Proposed: Kills every tween and puts the view at [param target] in its rest pose (reconciliation, skip_to_end):
## offsets zero, fades, tints, flashes and auras at their end values.
func snap_to(target: Vector2) -> void:
	_kill(_walk_tween)
	_walk_tween = null
	_kill(_motion_tween)
	_motion_tween = null
	_kill(_shake_tween)
	_shake_tween = null
	_kill(_drop_tween)
	_drop_tween = null
	_release_apex()
	# Milestone 21 step 1: the recoil and the bar's knock end at rest (a pile's held hover lift stays).
	_settle_springs()
	_lunge_offset = Vector2.ZERO
	_shake_offset = Vector2.ZERO
	_drop_offset = Vector2.ZERO
	_apply_model_offset()
	z_index = _base_z
	cell = DungeonView.cell_of(target)
	_target_pos = target
	_apply_walk(target)
	finish_effects()


## Addition: ends every non-motion effect at its end value (fade, tint, flash, auras).
func finish_effects() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_kill(_fade_tween)
		modulate.a = _target_alpha
	_fade_tween = null
	visible = not fog_hidden
	if _tint_tween != null and _tint_tween.is_valid():
		_kill(_tint_tween)
		_apply_corpse_tint(1.0)
	_tint_tween = null
	if _flash_tween != null and _flash_tween.is_valid():
		_kill(_flash_tween)
		_set_flash_amount(0.0)
		_restore_outline()
	_flash_tween = null
	if _open_tween != null and _open_tween.is_valid():
		_kill(_open_tween)
		_show_lid(_opened)
	_open_tween = null
	if _dither != 0:
		_end_dither(_dither == 1)
	if _dissolve_material != null:
		_set_dissolve(1.0)
	for tag: StringName in _aura_tweens.keys():
		var tween: Tween = _aura_tweens[tag]
		_kill(tween)
		_aura_alpha[tag] = 1.0 if int(_aura_count.get(tag, 0)) > 0 else 0.0
	_aura_tweens.clear()
	if _auras != null:
		_auras.queue_redraw()


## Addition: the position the view rests at or walks to.
func target_position() -> Vector2:
	return _target_pos


## Addition: the exact position of the walk now; the node's position is it rounded to whole pixels (walk_to).
func walk_position() -> Vector2:
	return _walk_pos


## Addition: the alpha the view rests at or fades to.
func target_alpha() -> float:
	return _target_alpha


## Addition: the offset of %Model from the cell centre (zero at rest).
func model_offset() -> Vector2:
	return _model.position if _model != null else Vector2.ZERO


## Proposed: Whether a tween of this view is running.
func is_animating() -> bool:
	return _running(_walk_tween) or _running(_motion_tween) or _running(_shake_tween) or _running(_drop_tween) \
			or _running(_fade_tween) or _running(_flash_tween) or _running(_tint_tween) or _running(_open_tween) \
			or not _aura_tweens.is_empty() or has_live_spring()


## Addition: whether the node is walking.
func is_walking() -> bool:
	return _walk_tween != null and _walk_tween.is_valid() and _walk_tween.is_running()


## Addition: whether the current (or last) walk is a chained step, LINEAR, rather than an isolated SINE in-out one
## (decision 3: walking never stops at cell centres; tests).
func is_walk_linear() -> bool:
	return _walk_linear


## Addition: the texture of a pile: its single item's world sprite, else the pile template's generic one (content
## status).
static func pile_texture(entity: Entity) -> Texture2D:
	var generic: Texture2D = entity.template.texture if entity.template != null else null
	var first: ItemDef = null
	var amount := 0
	for stack: ItemStack in entity.pile:
		if stack == null or stack.def == null:
			continue
		amount += stack.count
		if first == null:
			first = stack.def
		elif stack.def != first:
			return generic
	if first == null:
		return generic
	# DECISIONS CU32: a pile of coins grows with its amount.
	if first.is_currency:
		return gold_pile_texture(amount)
	var tex := first.world_texture_or_icon()
	return tex if tex != null else generic


## Addition (DECISIONS CU32, CU69): the `item/gold` drawing of a pile of [param amount] coins: the last band of
## [constant GOLD_PILES] whose least amount it reaches (1, 2, 3, 4, 5 and 6, 7 to 9, 10 to 14, 15 to 19, 20 to 29, 30
## to 49, 50 to 99, 100 to 199, 200 and more).
static func gold_pile_texture(amount: int) -> Texture2D:
	var path := String(GOLD_PILES[0][1])
	for band: Array in GOLD_PILES:
		if amount >= int(band[0]):
			path = String(band[1])
	if not _gold_textures.has(path):
		_gold_textures[path] = load(path) as Texture2D
	return _gold_textures[path]


## Addition: the condition ids of [param entity], newest first (what set_conditions shows).
static func condition_ids_of(entity: Entity) -> Array[StringName]:
	var out: Array[StringName] = []
	if entity == null or entity.conditions == null:
		return out
	var list := entity.conditions.instances()
	for i in range(list.size() - 1, -1, -1):
		var inst := list[i]
		if inst != null and inst.def != null:
			out.append(inst.def.id)
	return out


## Addition: the aura tags (SpawnVisualConditionEffect attachment ids) of [param entity]'s conditions.
static func aura_tags_of(entity: Entity) -> Array[StringName]:
	var out: Array[StringName] = []
	if entity == null or entity.conditions == null:
		return out
	for inst: ConditionInstance in entity.conditions.instances():
		if inst == null or inst.def == null:
			continue
		for effect: ConditionEffect in inst.def.effects:
			var visual := effect as SpawnVisualConditionEffect
			if visual != null and not visual.attachment_id.is_empty() and not out.has(visual.attachment_id):
				out.append(visual.attachment_id)
	return out


## Addition: the status badge texture of condition [param id] (UI_DESIGN 3.7), or null. Addition (DECISIONS CU22,
## UI_DESIGN 28.3): the condition's own [member ConditionDef.badge] first; [constant BADGE_PATHS] stays the fallback
## for a condition without one.
static func badge_texture(id: StringName) -> Texture2D:
	var def := DB.get_def(id) as ConditionDef
	if def != null and def.badge != null:
		return def.badge
	if not BADGE_PATHS.has(id):
		return null
	if not _badge_textures.has(id):
		_badge_textures[id] = load(BADGE_PATHS[id]) as Texture2D
	return _badge_textures[id]


## Addition: the Guard aura drawn behind the sprite (UI_DESIGN 9.3, 11.3): the skin's AURA_SKIN_PATH when it exists,
## else the placeholder aura_image as a texture, made once and shared. Either is drawn at 1:1 on whole pixels, so the
## bubble scales with the pixel art at every factor (2.1).
static func aura_texture() -> Texture2D:
	if _aura_texture == null:
		if ResourceLoader.exists(AURA_SKIN_PATH):
			_aura_texture = load(AURA_SKIN_PATH) as Texture2D
		if _aura_texture == null:
			_aura_texture = ImageTexture.create_from_image(aura_image())
	return _aura_texture


## Addition: the placeholder Guard aura as AURA_SIZE² pixels in UiPalette.GUARD_AURA (UI_DESIGN 9.3: a 1-px rim and a
## faint fill): the disc of the pixels whose centre lies within AURA_RADIUS of AURA_CENTER; its rim (a pixel with a
## side neighbour outside the disc) at the rim alpha over the fill, the inside at the fill alpha, never anti-aliased.
static func aura_image() -> Image:
	var image := Image.create_empty(AURA_SIZE, AURA_SIZE, false, Image.FORMAT_RGBA8)
	var c := UiPalette.GUARD_AURA
	var fill_alpha := c.a * 0.45
	var rim_alpha := minf(1.0, c.a * 1.6)
	var rim_over_fill := rim_alpha + fill_alpha * (1.0 - rim_alpha)
	for y in AURA_SIZE:
		for x in AURA_SIZE:
			if not _in_aura(x, y):
				continue
			var inner := _in_aura(x - 1, y) and _in_aura(x + 1, y) and _in_aura(x, y - 1) and _in_aura(x, y + 1)
			image.set_pixel(x, y, Color(c.r, c.g, c.b, fill_alpha if inner else rim_over_fill))
	return image


## Addition: the shared VisualTimings defaults.
static func default_timings() -> VisualTimings:
	if _shared_timings == null:
		_shared_timings = VisualTimings.defaults()
	return _shared_timings


func _timings() -> VisualTimings:
	if timings == null:
		timings = default_timings()
	return timings


static func _in_aura(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= AURA_SIZE or y >= AURA_SIZE:
		return false
	return (Vector2(x + 0.5, y + 0.5) - AURA_CENTER).length_squared() <= AURA_RADIUS * AURA_RADIUS


func _z_for(entity: Entity) -> int:
	if is_hero:
		return Z_HERO
	# Milestone 22 step 3: damaging ground lies on the floor with the traps, under piles and actors.
	if Traps.is_trap(entity) or entity.hazard != null:
		return Z_TRAP
	if entity.life == Enums.LifeState.CORPSE:
		return Z_CORPSE
	if entity.stats != null:
		return Z_ACTOR
	if entity.interact == Enums.InteractKind.STAIRS_DOWN or entity.interact == Enums.InteractKind.EXIT:
		return Z_FEATURE
	if not entity.pile.is_empty() and not entity.blocks_movement:
		return Z_PILE
	if entity.template != null and entity.template.can_move:
		return Z_ACTOR
	return Z_PROP


func _shows_pile() -> bool:
	return _body != null and _body.texture != null and _body.texture != _closed_texture \
			and _body.texture != _open_texture


func _offset_toward(target: Vector2, distance: float) -> Vector2:
	var toward := target - position
	var s := Vector2(signf(toward.x), signf(toward.y))
	if s == Vector2.ZERO:
		return Vector2.ZERO
	return (s.normalized() * distance).round()


func _apply_walk(at: Vector2) -> void:
	_walk_pos = at
	position = at.round()
	moved.emit()


func _on_walk_done() -> void:
	_walk_end = UiMotion.now()
	_walk_tween = null


func _set_lunge(offset_px: Vector2) -> void:
	_lunge_offset = offset_px
	_apply_model_offset()


func _set_shake(offset_px: Vector2) -> void:
	_shake_offset = offset_px
	_apply_model_offset()


func _set_drop(offset_px: Vector2) -> void:
	_drop_offset = offset_px
	_apply_model_offset()


func _apply_model_offset() -> void:
	# Whole pixels, like the walk: a lunge or a spawn drop in progress never draws between the canvas pixels.
	if _model != null:
		_model.position = (_lunge_offset + _shake_offset + _drop_offset + _lift_offset + _cheer_offset).round()


func _on_motion_done() -> void:
	_motion_tween = null
	z_index = _base_z


func _is_moving_model() -> bool:
	return _motion_tween != null and _motion_tween.is_valid() and _motion_tween.is_running()


func _release_apex() -> void:
	var pulse := _apex
	_apex = null
	if pulse != null:
		pulse.fire()


func _finish_hide() -> void:
	_fade_tween = null
	if fog_hidden:
		visible = false
		modulate.a = _target_alpha
	display_changed.emit()


func _fade_alpha_to(alpha: float, duration: float, trans: Tween.TransitionType, easing: Tween.EaseType) -> void:
	_kill(_fade_tween)
	_fade_tween = null
	if duration <= 0.0 or not is_inside_tree():
		modulate.a = alpha
		display_changed.emit()
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, ^"modulate:a", alpha, duration).set_trans(trans).set_ease(easing)
	_fade_tween.tween_callback(_on_fade_done)


func _on_fade_done() -> void:
	_fade_tween = null
	display_changed.emit()


func _apply_corpse_tint(progress: float) -> void:
	var look := _look_node()
	if look != null:
		look.modulate = Color.WHITE.lerp(UiPalette.CORPSE, progress)


func _look_node() -> CanvasItem:
	if _doll == null:
		return null
	if uses_doll:
		return _doll
	return _body


## Addition (milestone 22 step 3, the user's change to DECISIONS LV15: "an aura that is big enough to invade the
## neighboring tiles a bit [...] maybe a shader on their body as well"): a boss's aura and glow on ([param on]) or off.
## Amended 2026-11-14 (DECISIONS BL4; the user: "I do not like the circle on the floor effect [...] I meant particles,
## something like the classic dragonball ki/aura but slow and calmer"): no halo sprite; the aura is the particles
## DungeonView raises round a living boss ([method boss_aura_shown], BossKi); the glow is flash_white's boss rim, in
## [member boss_aura_color].
func _set_boss_look(on: bool) -> void:
	_boss_aura_on = on
	if on or _material != null:
		var mat := _ensure_material()
		mat.set_shader_parameter(&"boss_glow", 1.0 if on else 0.0)
		mat.set_shader_parameter(&"boss_glow_color", boss_aura_color)
		mat.set_shader_parameter(&"boss_still", reduce_flashing)


## Addition (milestone 22 step 3; tests; amended 2026-11-14, DECISIONS BL4): whether the boss's aura shows (a living
## boss: DungeonView raises its particles while the player sees it).
func boss_aura_shown() -> bool:
	return is_boss and _boss_aura_on


## Addition (2026-11-14, DECISIONS UL18): whether this view draws an item pile (its loot aura's ki).
func is_pile_view() -> bool:
	return _is_pile


## Addition (DECISIONS BL4, the user's "as close to the enemy shade as possible"): the points round its drawing a
## boss's aura rises from, view-local: BossKi.outline of the body's texture and, when it is drawn tall, its head's.
func aura_points() -> PackedVector2Array:
	var body: Texture2D = _body.texture if _body != null else null
	var head: Texture2D = _head.texture if _head != null and _head.texture != null and not uses_doll else null
	return BossKi.outline(body, head)


## Addition (milestone 22 step 3; tests): the boss glow's strength on the look's material (0 without one).
func boss_glow() -> float:
	if _material == null:
		return 0.0
	var value: Variant = _material.get_shader_parameter(&"boss_glow")
	return float(value) if value != null else 0.0


func _ensure_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = _FLASH_SHADER
		var look := _look_node()
		# Milestone 20 step 5: a dissolve or a dithered fade keeps its own material until it ends.
		if look != null and _dissolve_material == null:
			look.material = _material
	return _material


func _set_flash_amount(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"amount", value)


func _end_kill_flash() -> void:
	_flash_tween = null
	_set_flash_amount(0.0)
	_restore_outline()


# The dissolve's material goes on the look node (the flash material comes off: the kill flash is over).
func _begin_dissolve() -> void:
	if _dissolve_material == null:
		_dissolve_material = ShaderMaterial.new()
		_dissolve_material.shader = _DISSOLVE_SHADER
		_dissolve_material.set_shader_parameter(&"edge_color", UiPalette.VOID)
	_dissolve_material.set_shader_parameter(&"progress", 0.0)
	var look := _look_node()
	if look != null:
		look.material = _dissolve_material


func _set_dissolve(value: float) -> void:
	if _dissolve_material != null:
		_dissolve_material.set_shader_parameter(&"progress", value)


func _on_dissolved() -> void:
	_fade_tween = null
	if _dissolve_material != null:
		_dissolve_material.set_shader_parameter(&"progress", 1.0)
	modulate.a = 0.0
	display_changed.emit()


# Milestone 20 step 5: a dithered fade's end: the alpha it rests at, and the look node's own material back.
func _end_dither(out: bool) -> void:
	_fade_tween = null
	_dither = 0
	_restore_look_material()
	if not fog_hidden:
		modulate.a = 0.0 if out else 1.0
	display_changed.emit()


# A dithered fade cut short (another fade, the fog, a death's dissolve): the look node gets its own material back.
func _stop_dither() -> void:
	if _dither == 0:
		return
	_dither = 0
	_restore_look_material()


func _restore_look_material() -> void:
	_dissolve_material = null
	var look := _look_node()
	if look != null:
		look.material = _material


static func _presentation_rng() -> RandomNumberGenerator:
	if _fx_rng == null:
		_fx_rng = RandomNumberGenerator.new()
		_fx_rng.randomize()
	return _fx_rng


# The chest's lid during its pop: open or closed (a pile shown on the chest keeps its look).
func _show_lid(open: bool) -> void:
	if uses_doll or _body == null or _shows_pile():
		return
	var tex := _open_texture if open and _open_texture != null else _closed_texture
	if tex != null:
		_body.texture = tex


func _on_open_done() -> void:
	_open_tween = null
	_show_lid(_opened)


func _restore_outline() -> void:
	var mat := _ensure_material()
	var outline := Color(0.0, 0.0, 0.0, 0.0)
	if alive and (not is_hero or (_doll != null and _doll.composite() != null)):
		if _highlight == HIGHLIGHT_HOVER:
			outline = UiPalette.TEXT
		elif _highlight == HIGHLIGHT_AIM:
			outline = UiPalette.ACCENT
	mat.set_shader_parameter(&"outline_color", outline)


func _fade_aura(tag: StringName, alpha: float, duration: float) -> void:
	var seconds := duration if duration >= 0.0 else _timings().aura_fade
	if _aura_tweens.has(tag):
		_kill(_aura_tweens[tag] as Tween)
		_aura_tweens.erase(tag)
	var from_alpha: float = _aura_alpha.get(tag, 0.0)
	if seconds <= 0.0 or not is_inside_tree() or from_alpha == alpha:
		_set_aura_alpha(alpha, tag)
		return
	var tween := create_tween()
	tween.tween_method(_set_aura_alpha.bind(tag), from_alpha, alpha, seconds).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_on_aura_done.bind(tag))
	_aura_tweens[tag] = tween


func _set_aura_alpha(alpha: float, tag: StringName) -> void:
	_aura_alpha[tag] = alpha
	if _auras != null:
		_auras.queue_redraw()


func _on_aura_done(tag: StringName) -> void:
	_aura_tweens.erase(tag)


# The auras behind the sprite: the aura texture centred on the tile, on whole pixels, faded by its alpha (UI_DESIGN
# 9.3, 11.3). A texture, not draw_circle / draw_arc: vector primitives are rasterised at the window's resolution
# under the canvas_items stretch, a texture scales with the pixel art (2.1).
func _draw_auras() -> void:
	# UI_DESIGN 26.4: a living champion stands on its halo, under the aura layer's other rings.
	if is_champion and alive:
		_auras.draw_texture(HALO_TEXTURE, (-HALO_TEXTURE.get_size() / 2.0).floor())
	# DECISIONS BL4: a living boss's aura is its particles (DungeonView's BossKi), never a halo here.
	var tex := aura_texture()
	if tex == null:
		return
	var top_left := (-tex.get_size() / 2.0).floor()
	for tag: StringName in _aura_alpha:
		var alpha: float = _aura_alpha[tag]
		if alpha <= 0.0:
			continue
		_auras.draw_texture(tex, top_left, Color(1.0, 1.0, 1.0, alpha))


static func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


static func _running(tween: Tween) -> bool:
	return tween != null and tween.is_valid() and tween.is_running()
