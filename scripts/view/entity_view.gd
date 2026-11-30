class_name EntityView
extends Node2D
## One entity on the island, keyed by its stable run id (GDD §17.3, §17.8, §16; DD's ARCHITECTURE §9, DECISIONS T6):
## its 128-px sprite on its cell with the engine-drawn shadow and disposition plate under it, the condition auras, and
## the tween and spring API the replay drives in world space. The node's position is the cell's centre; lunges, shakes,
## recoils and the idle bob move the %Model child (whose origin is the sprite's foot, texel (64, 112), so the hover
## springs and the hit squash lean and squash it on the ground), so the rest pose is always exact. The enemy HP bar
## and the status badges are drawn by EntityBars on the World-overlays layer from this view's displayed values. Scene:
## scenes/world/entity_view.tscn. WorldView makes the views lazily near the camera and recycles them ([method recycle]).
##
## The view never decides a beat: every duration comes from the caller (the replay), scaled for the animation speed and
## the fast-forward; optional durations default to VisualTimings. One tween per channel (walk, motion, shake, drop,
## fade, flash, tint, each aura); the motion, shake and drop offsets add up on %Model and each returns to zero. A walk
## that starts while another runs continues from where the view is, linearly, so continuous walking never stops at cell
## centres. Everything stands on whole world pixels (one physical pixel at UI factor ×2). What the view knows about its
## entity is copied at setup: the core disposes despawned entities.
##
## BE (GDD §17.3, §17.8, §16.2-16.5):
## - **Shadow and plate** (%Under): a dithered shadow by the template's size (a floater's detached and lighter) and,
##   for the templates that ask for one, a plate whose colour is the disposition (red, amber, green; the hero bone
##   white; the boss's colour, dashed, for its structures) and whose style is the rank (EntityLook).
## - **Idle**: BREATHE, FLOAT or BOSS bobs the sprite in whole texels on a sine with a random phase; the shadow and the
##   plate stay on the ground. Held by the hit-stop (WorldView stops the views' process).
## - **Facing**: a template that flips faces its last horizontal move or attack (dx ≠ 0; dx = 0 keeps it).
## - **Hover springs** (S1-S4): when its cell becomes hovered or aimed, a hidden tilt spring (k 150 / c 10, ±120 °/s,
##   the top leaning toward the pointer; ×1.5 on a boss) drives the sprite's rotation (k 600 / c 16) and a scale spring
##   (k 150 / c 10, −3 /s) squashes it, about its foot; never the hero; not re-kicked within 0.15 s. While they move the
##   body samples sharp-bilinear (flash_white's AA path), at rest nearest.
## - **Hit squash**: a hit kicks the sprite's x scale (−40 /s on k 1421 / c 30.2), advanced to its peak at once so a
##   hit-stop's frozen frame shows the impact.
## - **World pixels**: DD's recoil, lift and knock springs keep their DD pixel presets and are drawn ×4 (world px).

## The node moved (a walk step, a teleport, a snap); emitted from inside the walk tween so the camera keeps up.
signal moved
## The displayed HP, conditions, visibility or life changed (EntityBars redraws).
signal display_changed

## No outline.
const HIGHLIGHT_NONE := &""
## The hovered entity's outline.
const HIGHLIGHT_HOVER := &"hover"
## The aimed entity's outline while targeting.
const HIGHLIGHT_AIM := &"aim"

## Draw order inside WorldView's %Entities (GDD §17.4: piles under props under creatures under the hero; a lunging
## view above its victim); the fog (z 10) covers them all.
const Z_FEATURE := 0
## Damaging ground, on the floor under every pile, prop and creature.
const Z_TRAP := 0
const Z_CORPSE := 1
const Z_PILE := 2
const Z_PROP := 3
const Z_ACTOR := 4
const Z_HERO := 5
## The z of a view while it lunges or bumps.
const Z_LUNGING := 6
## A walk starting within this many seconds of the previous one is part of a chain (LINEAR, no stop).
const CHAIN_GAP := 0.05
## DD's world pixels to the island's (GDD §16.1: world-anchored distances are DD's ×4 in world px).
const WORLD_PX := 4.0
## The model's origin: the sprite's foot, texel (64, 112) of the cell, relative to the cell's centre.
const FOOT := Vector2(0.0, Grid.FOOT_Y - Grid.HALF)
## A hit's flash by its element key (VisualFacts.element_key); every other hit flashes white (GDD §16.4: + shadow).
const ELEMENT_FLASHES := {
	&"fire": Color("#FF8A3D"),
	&"cold": Color("#8FD3FF"),
	&"poison": Color("#8BE36B"),
	&"holy": Color("#F0CF7C"),
	&"shadow": Color("#B08CF0"),
}
## The body's dithered tint by condition, highest priority first: [condition id, colour, grey, flickers].
const STATUS_TINTS: Array = [
	[&"cond.stunned", Color(0.7, 0.7, 0.7), true, false],
	[&"cond.petrified", Color(0.7, 0.7, 0.7), true, false],
	[&"cond.frozen", Color(0.56, 0.83, 1.0), false, false],
	[&"cond.burn", Color(1.0, 0.54, 0.24), false, true],
	[&"cond.poisoned", Color(0.55, 0.89, 0.42), false, false],
	# BE (GDD §16.4): DD's frozen tint on chilled creatures.
	[&"cond.chilled", Color(0.56, 0.83, 1.0), false, false],
]
## The share of the body's texels a status tint takes (30 %, 5 of the 16 Bayer levels).
const STATUS_SHARE := 0.3
## The burn's flicker moves its pattern every this many seconds (held still by Reduce flashing).
const STATUS_FLICKER := 0.1
## The DD world springs' channels: the recoil, the HP bar's knock and a pile's hover lift.
const RECOIL_CHANNEL := &"recoil"
const BAR_CHANNEL := &"bar_knock"
const LIFT_CHANNEL := &"pile_lift"
## The bar's knock on a hit and on a crit, in DD pixels (EntityBars draws it ×2: 2 / 4 canvas px, GDD §16.4).
const BAR_KNOCK := 1
const BAR_KNOCK_CRIT := 2
## The status badges by condition id (Guarded shows the shield aura instead).
const BADGE_PATHS := {
	&"cond.burn": "res://assets/dcss/misc/brands/top_right/sticky_flame.png",
	&"cond.poisoned": "res://assets/dcss/misc/brands/top_right/poison_new.png",
	&"cond.weakened": "res://assets/dcss/misc/brands/top_right/drain.png",
	&"cond.enraged": "res://assets/dcss/misc/brands/top_right/might.png",
}
## At most this many status badges per entity.
const MAX_BADGES := 2
## The aura bubble drawn behind the sprite: its radius, texture side and centre, in world pixels (DD's ×4).
const AURA_RADIUS := 60.0
const AURA_SIZE := 128
const AURA_CENTER := Vector2(64.0, 68.0)
## The skin's Guard aura texture, drawn when the file exists; the placeholder (aura_image) otherwise.
const AURA_SKIN_PATH := "res://ui/skin/guard_aura.png"
## A boss's glow colour without a BossDef (DD's floor boss's crimson).
const BOSS_AURA_COLOR := BossRoom.AURA_COLOR
## A pile of coins by its amount (GDD §17.5: S 1-24, M 25-99, L 100+).
const GOLD_PILES: Array = [
	[1, "res://assets/sprites/props/coin_pile_s.png"],
	[25, "res://assets/sprites/props/coin_pile_m.png"],
	[100, "res://assets/sprites/props/coin_pile_l.png"],
]
## Hover springs (GDD §16.2 S1-S4): the tilt's, the rotation's and the scale's k / c, the kicks and the boss's factor.
const TILT_K := 150.0
const TILT_C := 10.0
const ROT_K := 600.0
const ROT_C := 16.0
const SCALE_K := 150.0
const SCALE_C := 10.0
const TILT_KICK := 120.0
const SCALE_KICK := -3.0
const BOSS_HOVER := 1.5
## A view is not hover-kicked again within this many seconds (GDD §16.2).
const REKICK := 0.15
## Hit squash (GDD §16.4): k / c, the kick on x and how far it is advanced at once (its peak).
const SQUASH_K := 1421.0
const SQUASH_C := 30.2
const SQUASH_KICK := -40.0
const SQUASH_PEAK := 2.0 / 60.0
## Rotation and scale kick caps (GDD §16.3).
const ROTATION_CAP := 360.0
const SCALE_CAP := 12.0

const _FLASH_SHADER := preload("res://scripts/view/flash_white.gdshader")
const _DISSOLVE_SHADER := preload("res://scripts/view/fx/dither_dissolve.gdshader")

## The Reduce flashing setting (applied by WorldView): a 1-px danger outline replaces the white hit flash, and cast
## pulses do not flash.
static var reduce_flashing: bool = false
## Interface motion Off (applied by WorldView): no hover springs and no idle bob.
static var motion_off: bool = false
## Gate C (GDD §15.8 Interface "Creature plates", §17.3; applied by WorldView): a Settings.PLATES_* value. Off hides
## every creature's plate (the hero keeps its rim); Threats only keeps the boss's, the structures' and the red ones.
static var plates_mode: int = Settings.PLATES_ON
## The hero's world position (WorldView sets it each frame): keyboard aim leans away from it.
static var hero_position: Vector2 = Vector2.ZERO

static var _shared_timings: VisualTimings = null
static var _fx_rng: RandomNumberGenerator = null
static var _badge_textures: Dictionary = {}
static var _aura_texture: Texture2D = null
static var _gold_textures: Dictionary = {}

## The stable id of the entity shown (never reused in a run).
var entity_id: int = 0
## The cell the view shows the entity in; it changes when a move starts, so WorldView.displayed_occupant agrees with
## the screen.
var cell: Vector2i = Vector2i.ZERO
## The durations the optional arguments default to (WorldView passes the replay's resource).
var timings: VisualTimings = null
## The entity is the player (never hidden by the fog, followed by the camera, never hover-kicked).
var is_hero: bool = false
## The entity has stats (it can show an HP bar).
var has_stats: bool = false
## The entity's faction (Enums.Faction).
var faction: int = Enums.Faction.NEUTRAL
## It blocks its cell while alive.
var blocks: bool = false
## Its interact kind (Enums.InteractKind).
var interact: int = Enums.InteractKind.NONE
## It moves by itself (template.can_move).
var can_move: bool = false
## Alive on screen (false from the corpse beat or a vanishing death on).
var alive: bool = true
## Shown as a corpse.
var is_corpse: bool = false
## The player has seen it (Entity.seen at setup, or shown in view since).
var seen: bool = false
## Hidden by the fog of war now.
var fog_hidden: bool = false
## A champion (GDD §11.8: DD's champion tint and slow gold aura; no plate style of its own).
var is_champion: bool = false
## A boss (the hunt's, Entity.boss_def, or DD's floor boss): its rim glows and WorldView raises its ki aura.
var is_boss: bool = false
## The boss's aura colour (its BossDef colour): its particles and its rim.
var boss_aura_color: Color = BOSS_AURA_COLOR
## Its shadow (Enums.ShadowSize), idle (Enums.IdleAnim) and whether it flips (its template's look, GDD §17).
var shadow_size: int = Enums.ShadowSize.NONE
var idle: int = Enums.IdleAnim.NONE
var flips: bool = false
## Its plate style (EntityLook.PLATE_*), colour and whether it is dashed.
var plate_style: int = EntityLook.PLATE_NONE
var plate_color: Color = EntityLook.PLATE_HOSTILE
var plate_dashed: bool = false
## The hunt boss's colour: a boss structure's plate (WorldView sets it).
var hunt_color: Color = Color("#3BA7B5")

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
var _walk_pos: Vector2 = Vector2.ZERO
var _target_alpha: float = 1.0
var _walk_end: float = -1000.0
var _walk_linear: bool = false
var _setup_frame: int = -1
var _lunge_offset: Vector2 = Vector2.ZERO
var _shake_offset: Vector2 = Vector2.ZERO
var _drop_offset: Vector2 = Vector2.ZERO
var _lift_offset: Vector2 = Vector2.ZERO
var _bar_offset: Vector2 = Vector2.ZERO
var _is_pile: bool = false
var _walk_tween: Tween = null
var _motion_tween: Tween = null
var _shake_tween: Tween = null
var _drop_tween: Tween = null
var _fade_tween: Tween = null
var _flash_tween: Tween = null
var _tint_tween: Tween = null
var _open_tween: Tween = null
var _material: ShaderMaterial = null
var _boss_aura_on: bool = false
var _dissolve_material: ShaderMaterial = null
var _apex: _Pulse = null
var _dither: int = 0
var _status: StringName = &""
var _status_flickers: bool = false
var _flicker_left: float = 0.0
var _glint: float = -1.0
# BE: the facing (true = the drawing mirrored), the idle's clock, period, phase and bob, the hover and squash springs,
# the last hover kick, whether the body samples sharp-bilinear now, and the textures under the sprite.
var _facing_left: bool = false
var _idle_clock: float = 0.0
var _idle_period: float = 0.0
var _idle_phase: float = 0.0
var _bob: float = 0.0
var _tilt := WorldSpring.new(TILT_K, TILT_C)
var _rot := WorldSpring.new(ROT_K, ROT_C)
var _scale := WorldSpring.new(SCALE_K, SCALE_C, 1.0)
var _squash := WorldSpring.new(SQUASH_K, SQUASH_C, 1.0)
var _last_kick: float = -1000.0
var _hover_acc: float = 0.0
var _smooth: bool = false
var _shadow_tex: Texture2D = null
var _shadow_floats: bool = false
var _plate_tex: Texture2D = null

@onready var _model: Node2D = %Model
@onready var _under: Node2D = %Under
@onready var _body: Sprite2D = %Body
@onready var _auras: Node2D = %Auras


# The apex of one lunge: its own signal, so a lunge cut short releases only its own awaiter.
class _Pulse extends RefCounted:
	signal fired

	func fire() -> void:
		fired.emit()


func _ready() -> void:
	_auras.draw.connect(_draw_auras)
	_under.draw.connect(_draw_under)
	_update_process()


func _enter_tree() -> void:
	if _model != null:
		_update_process()


func _exit_tree() -> void:
	# A view freed in the middle of a lunge still releases whoever awaits its apex.
	_release_apex()


func _process(delta: float) -> void:
	advance_status(delta)
	advance_life(delta)


## BE: the idle bob and the springs, [param delta] seconds on (its _process; tests step it). The hover springs ignore
## the Animation speed; the squash follows it (UiSpring.world_rate). The process runs only while something moves.
func advance_life(delta: float) -> void:
	if idle != Enums.IdleAnim.NONE and _idle_period > 0.0 and alive:
		_idle_clock += delta
		var bob := 0.0 if motion_off else EntityLook.idle_offset(idle, _idle_clock, _idle_period, _idle_phase)
		if bob != _bob:
			_bob = bob
			_place_body()
	if _tilt.is_live() or _rot.is_live() or _scale.is_live() or _squash.is_live():
		_advance_springs(delta)
	_update_process()


# The hover springs step together at DH's fixed step, the rotation chasing the tilt step by step (S2's target is S1);
# the squash steps on the Animation speed's clock.
func _advance_springs(delta: float) -> void:
	_hover_acc += maxf(delta, 0.0)
	var steps := 0
	while _hover_acc >= WorldSpring.STEP and steps < WorldSpring.MAX_STEPS:
		_tilt.step()
		_rot.target = _tilt.value
		_rot.step()
		_scale.step()
		_hover_acc -= WorldSpring.STEP
		steps += 1
	if steps >= WorldSpring.MAX_STEPS:
		_hover_acc = 0.0
	_squash.advance(delta * maxf(UiSpring.world_rate, 0.0))
	if not (_tilt.is_live() or _rot.is_live() or _scale.is_live() or _squash.is_live()):
		_tilt.settle()
		_rot.target = 0.0
		_rot.settle()
		_scale.settle()
		_squash.settle()
		_hover_acc = 0.0
	_apply_transform()


## The burn's flicker, [param delta] seconds on: its tint's pattern moves every [constant STATUS_FLICKER] seconds;
## Reduce flashing holds it still.
func advance_status(delta: float) -> void:
	if not _status_flickers or _material == null:
		return
	if reduce_flashing:
		_material.set_shader_parameter(&"status_shift", Vector2.ZERO)
		return
	_flicker_left -= delta
	if _flicker_left <= 0.0:
		_flicker_left = STATUS_FLICKER
		var rng := _presentation_rng()
		_material.set_shader_parameter(&"status_shift", Vector2(rng.randi_range(0, 3), rng.randi_range(0, 3)))


## The sprite's own opacity (its model's modulate).
func sprite_alpha() -> float:
	return _model.modulate.a if _model != null else 1.0


## A hit's flash colour by its [param element] key: fire, cold, poison, holy and shadow in their colours, white
## otherwise.
static func hit_flash_color(element: StringName) -> Color:
	return ELEMENT_FLASHES.get(element, Color.WHITE)


## The [constant STATUS_TINTS] row of the highest-priority condition of [param ids] ([] for none).
static func status_tint_of(ids: Array[StringName]) -> Array:
	for row: Array in STATUS_TINTS:
		if ids.has(row[0]):
			return row
	return []


## The condition whose tint shows (&"" for none; tests).
func status_tint() -> StringName:
	return _status


## A pile's glint: how far it has crossed the drawing (0 to 1), -1 for none.
func set_glint(sweep: float) -> void:
	if sweep == _glint:
		return
	_glint = sweep
	if _material == null and sweep < 0.0:
		return
	_ensure_material().set_shader_parameter(&"glint", sweep)


## The pile's glint now (-1 for none; tests).
func glint() -> float:
	return _glint


## Builds the look of [param entity] (its template's texture, a pile's top item, a chest; its shadow, plate, idle and
## facing) and places the view at [param at_cell], [param world_pos]; WorldView.spawn_view calls it.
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
	is_hero = entity.body != null or (entity.kind != null and entity.kind.kind_tag == &"player")
	has_stats = entity.stats != null
	faction = entity.faction
	blocks = entity.blocks_movement
	interact = entity.interact
	can_move = entity.can_move
	seen = entity.seen or is_hero
	alive = entity.life == Enums.LifeState.ALIVE
	is_corpse = entity.life == Enums.LifeState.CORPSE
	is_champion = entity.is_champion()
	is_boss = entity.is_boss() or entity.boss_def != null
	if entity.template != null:
		_closed_texture = entity.template.texture
		_open_texture = entity.template.open_texture
		shadow_size = entity.template.shadow
		idle = entity.template.idle
		flips = entity.template.flips
	if is_champion and entity.champion.look() != null:
		_closed_texture = entity.champion.look()
	if entity.is_boss() and entity.boss.look() != null:
		_closed_texture = entity.boss.look()
	if entity.boss_def != null:
		boss_aura_color = entity.boss_def.color
	elif entity.is_boss():
		boss_aura_color = entity.boss.aura_color()
	if idle == Enums.IdleAnim.NONE and is_boss:
		idle = Enums.IdleAnim.BOSS
	# Its period and phase, hashed from the id (presentation only, rule 3): a rebuilt view keeps them.
	var pick := float(TerrainLayers.cell_hash(Vector2i(entity_id, 7)) % 1000) / 1000.0
	_idle_period = EntityLook.idle_period(idle, pick)
	_idle_phase = float(TerrainLayers.cell_hash(Vector2i(entity_id, 13)) % 1000) / 1000.0
	_idle_clock = 0.0
	_set_boss_look(is_boss and alive)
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
	_update_process()


## BE: puts the view back to a blank state for the pool (WorldView recycles views instead of freeing them): every
## tween, spring, offset, material, flag and value reset; [method setup] makes it someone else.
func recycle() -> void:
	for tween: Tween in [_walk_tween, _motion_tween, _shake_tween, _drop_tween, _fade_tween, _flash_tween, _tint_tween,
			_open_tween]:
		_kill(tween)
	for tag: StringName in _aura_tweens.keys():
		_kill(_aura_tweens[tag] as Tween)
	_walk_tween = null
	_motion_tween = null
	_shake_tween = null
	_drop_tween = null
	_fade_tween = null
	_flash_tween = null
	_tint_tween = null
	_open_tween = null
	_aura_tweens.clear()
	_release_apex()
	for channel: StringName in [RECOIL_CHANNEL, BAR_CHANNEL, LIFT_CHANNEL]:
		var spring := UiSpring.find(self, channel)
		if spring != null:
			spring.settle()
	entity_id = 0
	cell = Vector2i.ZERO
	is_hero = false
	has_stats = false
	faction = Enums.Faction.NEUTRAL
	blocks = false
	interact = Enums.InteractKind.NONE
	can_move = false
	alive = true
	is_corpse = false
	seen = false
	fog_hidden = false
	is_champion = false
	is_boss = false
	boss_aura_color = BOSS_AURA_COLOR
	shadow_size = Enums.ShadowSize.NONE
	idle = Enums.IdleAnim.NONE
	flips = false
	plate_style = EntityLook.PLATE_NONE
	plate_dashed = false
	_hp = 0.0
	_hp_max = 0.0
	_ghost_from = 0.0
	_ghost_start = -1000.0
	_conditions.clear()
	_badges.clear()
	_aura_count.clear()
	_aura_alpha.clear()
	_highlight = HIGHLIGHT_NONE
	_closed_texture = null
	_open_texture = null
	_opened = false
	_base_z = Z_ACTOR
	_target_alpha = 1.0
	_walk_end = -1000.0
	_walk_linear = false
	_lunge_offset = Vector2.ZERO
	_shake_offset = Vector2.ZERO
	_drop_offset = Vector2.ZERO
	_lift_offset = Vector2.ZERO
	_bar_offset = Vector2.ZERO
	_is_pile = false
	_boss_aura_on = false
	_dither = 0
	_status = &""
	_status_flickers = false
	_flicker_left = 0.0
	_glint = -1.0
	_facing_left = false
	_idle_clock = 0.0
	_idle_period = 0.0
	_bob = 0.0
	_tilt.settle()
	_rot.target = 0.0
	_rot.settle()
	_scale.settle()
	_squash.settle()
	_last_kick = -1000.0
	_hover_acc = 0.0
	_material = null
	_dissolve_material = null
	_shadow_tex = null
	_plate_tex = null
	modulate = Color.WHITE
	visible = true
	z_index = Z_ACTOR
	if _body != null:
		_body.texture = null
		_body.material = null
		_body.modulate = Color.WHITE
		_body.flip_h = false
		_body.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_smooth = false
	if _model != null:
		_model.rotation = 0.0
		_model.scale = Vector2.ONE
	_apply_model_offset()
	_place_body()
	if _under != null:
		_under.visible = true
		_under.queue_redraw()
	if _auras != null:
		_auras.queue_redraw()
	set_process(false)


## Replaces the drawing the view shows for its entity; an open look and a pile still take precedence.
func set_base_look(texture: Texture2D) -> void:
	if texture == null or _body == null:
		return
	var pile := _shows_pile()
	_closed_texture = texture
	if _body.texture != texture and not (_opened and _open_texture != null) and not pile:
		_body.texture = texture


## The drawing the view shows (tests).
func shown_texture() -> Texture2D:
	return _body.texture if _body != null else null


## Rebuilds the look after a change the events do not carry (a pile's contents, a provoked creature's plate), at
## reconciliation.
func refresh_look(entity: Entity) -> void:
	if entity == null:
		return
	_is_pile = not entity.pile.is_empty() and not entity.blocks_movement and entity.stats == null
	var tex := _closed_texture
	if not entity.pile.is_empty():
		tex = pile_texture(entity)
	elif _opened and _open_texture != null:
		tex = _open_texture
	if _body.texture != tex:
		_body.texture = tex
	_refresh_under(entity)


## BE: whether the drawing is mirrored (it faces left).
func facing_left() -> bool:
	return _facing_left


## BE: faces the horizontal side of [param toward] (a world position) when the template flips and dx ≠ 0.
func face_toward(toward: Vector2) -> void:
	if not flips:
		return
	var dx := toward.x - _target_pos.x
	if absf(dx) < 0.5:
		return
	_facing_left = dx < 0.0
	if _body != null:
		_body.flip_h = _facing_left


## Tweens the view to [param target] over [param duration] (one step of a move wave). SINE in-out for an isolated move;
## LINEAR when [param linear] or when the previous walk is still running or ended under CHAIN_GAP ago.
func walk_to(target: Vector2, duration: float, linear: bool = false) -> void:
	face_toward(target)
	cell = Grid.cell_of(target)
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


## Lunges the model [param distance] world px toward [param target] over [param duration], then returns over [param
## return_duration]; the returned signal fires at the apex. It never fires inside this call; it fires early when the
## lunge is cut short, so an await on it always resumes.
func lunge_toward(target: Vector2, duration: float, return_duration: float = 0.08, distance: float = 44.0) -> Signal:
	_release_apex()
	face_toward(target)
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


## The interaction bump (a chest, a POI): out and back, no impact.
func bump_toward(target: Vector2, out_duration: float, back_duration: float, distance: float = 24.0) -> void:
	face_toward(target)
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


## Moves the view at once (the blink's fades are dither fades).
func teleport_to(target: Vector2) -> void:
	_kill(_walk_tween)
	_walk_tween = null
	cell = Grid.cell_of(target)
	_target_pos = target
	_apply_walk(target)


## The tick shake: the fixed pattern of VisualTimings (world px) scaled to [param strength] along [param direction];
## no direction shakes horizontally.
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
## flashing, over [param duration].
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


## The cast pulse: a recoil away from [param away_from] (VisualTimings.cast_recoil, world px) and a 40 % flash of
## [param color], out over [param duration] and back over as long.
func cast_pulse(away_from: Vector2, color: Color, duration: float) -> void:
	var t := _timings()
	face_toward(away_from)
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


## The recoil of a hit from [param from] (the attacker's world position): a KNOCK spring along the blow (DD's 2 px, a
## crit 3, the hero 1, drawn ×4: VisualTimings' 8 / 12 / 4 world px), with the HP bar's knock and the hit squash
## (GDD §16.4). [param out_duration] and [param back_duration] only tell whether it plays: none when both are 0 or
## outside the tree.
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
	_recoil_spring().kick(s.normalized() * UiSpring.knock_kick(maxi(1, roundi(distance / WORLD_PX))))
	_bar_spring().kick(Vector2(0.0, UiSpring.knock_kick(BAR_KNOCK_CRIT if crit else BAR_KNOCK)))
	squash(1.0)


## BE (GDD §16.4): the hit squash: the sprite's x scale kicked by −40 /s × [param strength], advanced to its peak at
## once (the frozen frame of a hit-stop shows it). None at the Instant speed.
func squash(strength: float = 1.0) -> void:
	if strength <= 0.0 or not is_inside_tree() or UiSpring.world_rate <= 0.0:
		return
	_squash.kick(SQUASH_KICK * strength, SCALE_CAP)
	var steps := int(roundf(SQUASH_PEAK / WorldSpring.STEP))
	for i in steps:
		_squash.step()
	_apply_transform()
	_update_process()


## The HP bar's drawn knock now, in DD pixels (EntityBars draws it ×2 canvas px; zero at rest).
func bar_offset() -> Vector2:
	return _bar_offset


## Whether a world spring of the view moves now (the recoil, the bar's knock, a pile's lift, the hover and squash).
func has_live_spring() -> bool:
	for channel: StringName in [RECOIL_CHANNEL, BAR_CHANNEL, LIFT_CHANNEL]:
		var spring := UiSpring.find(self, channel)
		if spring != null and spring.is_live():
			return true
	return _tilt.is_live() or _rot.is_live() or _scale.is_live() or _squash.is_live()


## A pile's drawing lifts (HOP, held 1 DD px: 4 world px) while [param on] and drops back after.
func lift_pile(on: bool) -> void:
	if not _is_pile and not (on == false and _lift_offset != Vector2.ZERO):
		return
	var spring := UiSpring.of(self, LIFT_CHANNEL, UiSpring.Preset.HOP, UiSpring.CLOCK_WORLD, _set_lift)
	if on:
		spring.set_target(Vector2(0.0, -UiSpring.HOP_LIFT))
		spring.kick(Vector2(0.0, -UiSpring.HOP_LIFT_KICK))
	else:
		spring.set_target(Vector2.ZERO)


## The pile's drawn lift now, world px (zero at rest).
func lift_offset() -> Vector2:
	return _lift_offset


## Whether the view shows a pile of items (its hover lifts it).
func is_pile() -> bool:
	return _is_pile


## BE (GDD §16.2 S1-S4): the hover kick: the tilt kicked ±120 °/s (the top toward [param side]: +1 right, −1 left)
## and the scale −3 /s, ×1.5 on a boss; never the hero, never within REKICK of the last, nothing with Interface
## motion Off. Returns whether it kicked.
func hover_kick(side: float) -> bool:
	if is_hero or motion_off or not is_inside_tree():
		return false
	var now := UiMotion.now()
	if now - _last_kick < REKICK:
		return false
	_last_kick = now
	var factor := BOSS_HOVER if is_boss else 1.0
	var lean := 1.0 if side >= 0.0 else -1.0
	_tilt.kick(TILT_KICK * factor * lean, ROTATION_CAP)
	_scale.kick(SCALE_KICK * factor, SCALE_CAP)
	_update_process()
	return true


## BE: the drawing's pose now (tests): (rotation in degrees, x scale, y scale).
func spring_pose() -> Vector3:
	return Vector3(_rot.shown(), _scale.shown() * _squash.shown(), _scale.shown())


## BE: the idle bob now, in texels (negative is up; tests).
func idle_bob() -> float:
	return _bob


func _recoil_spring() -> UiSpring:
	return UiSpring.of(self, RECOIL_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_WORLD, _set_recoil)


func _bar_spring() -> UiSpring:
	return UiSpring.of(self, BAR_CHANNEL, UiSpring.Preset.KNOCK, UiSpring.CLOCK_WORLD, _set_bar)


func _set_bar(offset_px: Vector2) -> void:
	_bar_offset = offset_px
	display_changed.emit()


func _set_lift(offset_px: Vector2) -> void:
	_lift_offset = offset_px * WORLD_PX
	_apply_model_offset()


func _set_recoil(offset_px: Vector2) -> void:
	_shake_offset = offset_px * WORLD_PX
	_apply_model_offset()


# Settles the world springs at once (a skip, a snap, a tick's shake taking the channel).
func _settle_springs() -> void:
	for channel: StringName in [RECOIL_CHANNEL, BAR_CHANNEL]:
		var spring := UiSpring.find(self, channel)
		if spring != null:
			spring.settle()
	_squash.settle()
	_apply_transform()


## The kill's flash: the body all white for [param duration], then its colours; with Reduce flashing a 1-px danger
## outline for as long instead.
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


## A vanishing death: after [param delay] (the kill flash), the body dissolves in the 4×4 Bayer order over
## [param duration], then the view is transparent. It stops counting as alive at once.
func dissolve(duration: float = -1.0, delay: float = 0.0) -> void:
	var seconds := duration if duration >= 0.0 else _timings().dissolve
	_stop_dither()
	_target_alpha = 0.0
	alive = false
	set_highlight(HIGHLIGHT_NONE)
	_refresh_under_hidden()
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


## A fade by the dissolve's Bayer order instead of alpha, over [param duration]: [param out] the body's pixels go, else
## they come back. The view stays alive and gets its own material back at the end.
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


## Whether a dithered fade runs: 1 out, -1 in, 0 none (tests).
func dither_state() -> int:
	return _dither


## The motion of an opening, after [method set_open]: a chest's lid pops (the open and closed drawings alternate once
## over [param chest_seconds]); anything else only swaps.
func play_open(chest_seconds: float = -1.0, _door_seconds: float = -1.0) -> void:
	var t := _timings()
	if not is_inside_tree():
		return
	if interact == Enums.InteractKind.CHEST and _open_texture != null:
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


## Whether the view dissolves now, or has dissolved (tests).
func is_dissolving() -> bool:
	return _dissolve_material != null


## How far the dissolve is (0 whole, 1 gone; tests).
func dissolve_progress() -> float:
	if _dissolve_material == null:
		return 0.0
	var value: Variant = _dissolve_material.get_shader_parameter(&"progress")
	return float(value) if value != null else 0.0


## The white amount of the flash material now (0 without one; tests).
func flash_amount() -> float:
	if _material == null:
		return 0.0
	var value: Variant = _material.get_shader_parameter(&"amount")
	return float(value) if value != null else 0.0


## The outline colour of the flash material now (transparent without one; tests).
func outline_color() -> Color:
	if _material == null:
		return Color(0.0, 0.0, 0.0, 0.0)
	var value: Variant = _material.get_shader_parameter(&"outline_color")
	if value is Color:
		return value
	return Color(0.0, 0.0, 0.0, 0.0)


## Tints the body to the corpse grey and moves it to the corpse layer; auras are never tinted. [param duration]: the
## tint.
func become_corpse(duration: float = -1.0) -> void:
	alive = false
	is_corpse = true
	_apply_status_tint()
	if is_boss:
		_set_boss_look(false)
	_refresh_under_hidden()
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


## Fades the whole view out over [param duration], multiplying the current alpha.
func fade_out(duration: float) -> void:
	_stop_dither()
	_target_alpha = 0.0
	_fade_alpha_to(0.0, duration, Tween.TRANS_LINEAR, Tween.EASE_IN_OUT)


## Fades the view in, dropping [param drop] world px into place (a spawn: 8; entering the field of view: 0). It starts
## from transparent unless a fade is running. It never unhides a view the fog hides.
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


## The HP the screen shows; a loss leaves a white ghost that holds bar_ghost_hold and drains over bar_ghost_drain.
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


## The displayed (current, maximum) HP.
func displayed_hp() -> Vector2:
	return Vector2(_hp, _hp_max)


## The HP the loss ghost reaches to at engine time [param now].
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


## Whether the loss ghost is still showing at [param now].
func has_ghost(now: float) -> bool:
	return ghost_value(now) > _hp


## Shows or hides the persistent aura [param tag] (ATTACH / DETACH), fading over [param duration]; counted per tag.
func set_attachment(tag: StringName, on: bool, duration: float = -1.0) -> void:
	var count: int = _aura_count.get(tag, 0)
	count = count + 1 if on else maxi(0, count - 1)
	_aura_count[tag] = count
	_fade_aura(tag, 1.0 if count > 0 else 0.0, duration)


## Exactly the auras [param tags] (reconciliation).
func set_auras(tags: Array[StringName], duration: float = 0.0) -> void:
	for tag: StringName in _aura_count.keys():
		if not tags.has(tag):
			_aura_count[tag] = 0
			_fade_aura(tag, 0.0, duration)
	for tag: StringName in tags:
		if int(_aura_count.get(tag, 0)) <= 0:
			_aura_count[tag] = 1
			_fade_aura(tag, 1.0, duration)


## The auras shown (attached), in no particular order.
func aura_tags() -> Array[StringName]:
	var out: Array[StringName] = []
	for tag: StringName in _aura_count.keys():
		if int(_aura_count[tag]) > 0:
			out.append(tag)
	return out


## The condition ids whose status badges EntityBars draws, newest first.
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


func _apply_status_tint() -> void:
	var row := status_tint_of(_conditions) if alive and not is_corpse else []
	var id: StringName = row[0] if not row.is_empty() else &""
	if id == _status:
		return
	_status = id
	_status_flickers = not row.is_empty() and bool(row[3])
	if row.is_empty() and _material == null:
		_update_process()
		return
	var mat := _ensure_material()
	mat.set_shader_parameter(&"status_share", STATUS_SHARE if not row.is_empty() else 0.0)
	if not row.is_empty():
		mat.set_shader_parameter(&"status_color", row[1])
		mat.set_shader_parameter(&"status_grey", bool(row[2]))
	mat.set_shader_parameter(&"status_shift", Vector2.ZERO)
	_flicker_left = 0.0
	_update_process()


## The displayed condition ids.
func condition_ids() -> Array[StringName]:
	return _conditions.duplicate()


## The status badges to draw (at most two), in display order.
func badges() -> Array[Texture2D]:
	return _badges


## Swaps a chest to its opened sprite (OPEN).
func set_open(opened: bool) -> void:
	_opened = opened
	if _body == null:
		return
	var tex := _open_texture if opened and _open_texture != null else _closed_texture
	if tex != null and _body.texture != tex and not _shows_pile():
		_body.texture = tex


## Hides the view on a cell out of the field of view (corpses, piles, props stay drawn once seen; the hero never
## hides). The change fades over [param duration] (default VisualTimings.view_fade), except in the frame the view was
## set up.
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


## Whether it stays drawn out of view once seen (not a living thing that moves or fights).
func is_remembered() -> bool:
	return not (alive and (can_move or has_stats))


## The outline: HIGHLIGHT_NONE, HIGHLIGHT_HOVER or HIGHLIGHT_AIM (a 1-px silhouette outline in text or accent). BE: a
## view becoming hovered or aimed takes the hover kick, leaning toward the pointer (aimed: away from the hero).
func set_highlight(kind: StringName) -> void:
	if kind == _highlight:
		return
	var was := _highlight
	_highlight = kind
	lift_pile(kind == HIGHLIGHT_HOVER)
	if was == HIGHLIGHT_NONE and kind != HIGHLIGHT_NONE and alive and is_inside_tree():
		var side := 1.0
		if kind == HIGHLIGHT_HOVER:
			side = signf(get_global_mouse_position().x - global_position.x)
		else:
			side = signf(global_position.x - hero_position.x)
		hover_kick(side if side != 0.0 else 1.0)
	if _material == null and kind == HIGHLIGHT_NONE:
		return
	_restore_outline()


## The outline shown.
func highlight() -> StringName:
	return _highlight


## Kills every tween and puts the view at [param target] in its rest pose (reconciliation, skip_to_end).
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
	_settle_springs()
	_lunge_offset = Vector2.ZERO
	_shake_offset = Vector2.ZERO
	_drop_offset = Vector2.ZERO
	_apply_model_offset()
	z_index = _base_z
	cell = Grid.cell_of(target)
	_target_pos = target
	_apply_walk(target)
	finish_effects()


## Ends every non-motion effect at its end value (fade, tint, flash, auras).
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


## The position the view rests at or walks to.
func target_position() -> Vector2:
	return _target_pos


## The exact position of the walk now; the node's position is it rounded to whole pixels.
func walk_position() -> Vector2:
	return _walk_pos


## The alpha the view rests at or fades to.
func target_alpha() -> float:
	return _target_alpha


## The offset of the drawing from its rest (zero at rest; the idle bob aside).
func model_offset() -> Vector2:
	return _model.position - FOOT if _model != null else Vector2.ZERO


## Whether a tween or a spring of this view is running.
func is_animating() -> bool:
	return _running(_walk_tween) or _running(_motion_tween) or _running(_shake_tween) or _running(_drop_tween) \
			or _running(_fade_tween) or _running(_flash_tween) or _running(_tint_tween) or _running(_open_tween) \
			or not _aura_tweens.is_empty() or has_live_spring()


## Whether the node is walking.
func is_walking() -> bool:
	return _walk_tween != null and _walk_tween.is_valid() and _walk_tween.is_running()


## Whether the current (or last) walk is a chained step (LINEAR) rather than an isolated SINE in-out one.
func is_walk_linear() -> bool:
	return _walk_linear


## The texture of a pile: its single item's world sprite, a coin pile by amount, else the pile template's sack.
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
	if first.is_currency:
		return gold_pile_texture(amount)
	var tex := first.world_texture_or_icon()
	return tex if tex != null else generic


## The coin pile drawing of [param amount] coins (GDD §17.5: S 1-24, M 25-99, L 100+).
static func gold_pile_texture(amount: int) -> Texture2D:
	var path := String(GOLD_PILES[0][1])
	for band: Array in GOLD_PILES:
		if amount >= int(band[0]):
			path = String(band[1])
	if not _gold_textures.has(path):
		_gold_textures[path] = load(path) as Texture2D
	return _gold_textures[path]


## The condition ids of [param entity], newest first.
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


## The aura tags (SpawnVisualConditionEffect attachment ids) of [param entity]'s conditions.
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


## The status badge texture of condition [param id]: its own badge, else [constant BADGE_PATHS], else null.
static func badge_texture(id: StringName) -> Texture2D:
	var def := DB.get_def(id) as ConditionDef
	if def != null and def.badge != null:
		return def.badge
	if not BADGE_PATHS.has(id):
		return null
	if not _badge_textures.has(id):
		_badge_textures[id] = load(BADGE_PATHS[id]) as Texture2D
	return _badge_textures[id]


## The Guard aura drawn behind the sprite: the skin's texture when it exists, else the placeholder.
static func aura_texture() -> Texture2D:
	if _aura_texture == null:
		if ResourceLoader.exists(AURA_SKIN_PATH):
			_aura_texture = load(AURA_SKIN_PATH) as Texture2D
		if _aura_texture == null:
			_aura_texture = ImageTexture.create_from_image(aura_image())
	return _aura_texture


## The placeholder Guard aura (a 4-texel rim and a faint fill) as AURA_SIZE² pixels in UiPalette.GUARD_AURA.
static func aura_image() -> Image:
	var image := Image.create_empty(AURA_SIZE, AURA_SIZE, false, Image.FORMAT_RGBA8)
	var c := UiPalette.GUARD_AURA
	var fill_alpha := c.a * 0.45
	var rim_alpha := minf(1.0, c.a * 1.6)
	var rim_over_fill := rim_alpha + fill_alpha * (1.0 - rim_alpha)
	for y in AURA_SIZE:
		for x in AURA_SIZE:
			var d := (Vector2(x + 0.5, y + 0.5) - AURA_CENTER).length()
			if d > AURA_RADIUS:
				continue
			image.set_pixel(x, y, Color(c.r, c.g, c.b, fill_alpha if d < AURA_RADIUS - 4.0 else rim_over_fill))
	return image


## The shared VisualTimings defaults.
static func default_timings() -> VisualTimings:
	if _shared_timings == null:
		_shared_timings = VisualTimings.defaults()
	return _shared_timings


func _timings() -> VisualTimings:
	if timings == null:
		timings = default_timings()
	return timings


func _z_for(entity: Entity) -> int:
	if is_hero:
		return Z_HERO
	if entity.hazard != null:
		return Z_TRAP
	if entity.life == Enums.LifeState.CORPSE:
		return Z_CORPSE
	if entity.stats != null:
		return Z_ACTOR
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
	if _model != null:
		_model.position = FOOT + (_lunge_offset + _shake_offset + _drop_offset + _lift_offset).round()


# The sprite (and its auras) at the cell's centre plus the idle bob; the shadow and the plate stay on the ground.
func _place_body() -> void:
	var at := Vector2(0.0, -FOOT.y + _bob)
	if _body != null:
		_body.position = at
	if _auras != null:
		_auras.position = at


# The hover and squash springs on %Model (rotation about the foot, scale x hover × squash), and the body's sampling:
# sharp-bilinear while they move, nearest at rest.
func _apply_transform() -> void:
	if _model == null:
		return
	var alpha := clampf(_hover_acc / WorldSpring.STEP, 0.0, 1.0)
	var rotation_deg := _rot.shown_at(alpha)
	var hover_scale := _scale.shown_at(alpha)
	var squash_x := _squash.shown()
	_model.rotation_degrees = rotation_deg
	_model.scale = Vector2(hover_scale * squash_x, hover_scale)
	var moving := absf(rotation_deg) > 0.01 or absf(hover_scale - 1.0) > 0.001 or absf(squash_x - 1.0) > 0.001
	if moving != _smooth:
		_smooth = moving
		if _body != null:
			_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if moving \
					else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		if moving or _material != null:
			_ensure_material().set_shader_parameter(&"sharp", moving)


func _update_process() -> void:
	var bobbing := idle != Enums.IdleAnim.NONE and _idle_period > 0.0 and alive and not motion_off
	var springing := _tilt.is_live() or _rot.is_live() or _scale.is_live() or _squash.is_live()
	set_process(is_inside_tree() and (bobbing or springing or _status_flickers))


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
	if _body != null:
		_body.modulate = Color.WHITE.lerp(UiPalette.CORPSE, progress)


# A boss's glow on or off: flash_white's boss rim in [member boss_aura_color]; its ki is WorldView's BossKi.
func _set_boss_look(on: bool) -> void:
	_boss_aura_on = on
	if on or _material != null:
		var mat := _ensure_material()
		mat.set_shader_parameter(&"boss_glow", 1.0 if on else 0.0)
		mat.set_shader_parameter(&"boss_glow_color", boss_aura_color)
		mat.set_shader_parameter(&"boss_still", reduce_flashing)


## Whether the boss's aura shows (a living boss: WorldView raises its particles while the player sees it).
func boss_aura_shown() -> bool:
	return is_boss and _boss_aura_on


## Whether this view draws an item pile (its loot aura's ki).
func is_pile_view() -> bool:
	return _is_pile


## The points round its drawing a boss's aura rises from, view-local (BossKi.outline of the body's texture).
func aura_points() -> PackedVector2Array:
	var body: Texture2D = _body.texture if _body != null else null
	return BossKi.outline(body, null)


## The boss glow's strength on the look's material (0 without one; tests).
func boss_glow() -> float:
	if _material == null:
		return 0.0
	var value: Variant = _material.get_shader_parameter(&"boss_glow")
	return float(value) if value != null else 0.0


## BE: the shadow and plate textures drawn under the sprite, [shadow, plate] (tests).
func under_textures() -> Array[Texture2D]:
	return [_shadow_tex, _plate_tex]


func _ensure_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = _FLASH_SHADER
		if _body != null and _dissolve_material == null:
			_body.material = _material
	return _material


func _set_flash_amount(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter(&"amount", value)


func _end_kill_flash() -> void:
	_flash_tween = null
	_set_flash_amount(0.0)
	_restore_outline()


func _begin_dissolve() -> void:
	if _dissolve_material == null:
		_dissolve_material = ShaderMaterial.new()
		_dissolve_material.shader = _DISSOLVE_SHADER
		_dissolve_material.set_shader_parameter(&"edge_color", UiPalette.VOID)
	_dissolve_material.set_shader_parameter(&"progress", 0.0)
	if _body != null:
		_body.material = _dissolve_material
	if _under != null:
		_under.visible = false


func _set_dissolve(value: float) -> void:
	if _dissolve_material != null:
		_dissolve_material.set_shader_parameter(&"progress", value)


func _on_dissolved() -> void:
	_fade_tween = null
	if _dissolve_material != null:
		_dissolve_material.set_shader_parameter(&"progress", 1.0)
	modulate.a = 0.0
	display_changed.emit()


func _end_dither(out: bool) -> void:
	_fade_tween = null
	_dither = 0
	_restore_look_material()
	if not fog_hidden:
		modulate.a = 0.0 if out else 1.0
	display_changed.emit()


func _stop_dither() -> void:
	if _dither == 0:
		return
	_dither = 0
	_restore_look_material()


func _restore_look_material() -> void:
	_dissolve_material = null
	if _body != null:
		_body.material = _material
	if _under != null:
		_under.visible = true


static func _presentation_rng() -> RandomNumberGenerator:
	if _fx_rng == null:
		_fx_rng = RandomNumberGenerator.new()
		_fx_rng.randomize()
	return _fx_rng


func _show_lid(open: bool) -> void:
	if _body == null or _shows_pile():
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
	if alive:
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


# The shadow and the plate by the entity's look now (a provoked creature's plate turns red).
func _refresh_under(entity: Entity) -> void:
	_shadow_floats = idle == Enums.IdleAnim.FLOAT
	# GDD §17.3: a shadow under every occupant; the hero's template names none, so it takes M.
	var size := shadow_size if not (is_hero and shadow_size == Enums.ShadowSize.NONE) else Enums.ShadowSize.M
	_shadow_tex = EntityLook.shadow_texture(size, _shadow_floats) if alive or not has_stats else null
	plate_style = EntityLook.plate_style(entity, is_hero)
	plate_color = EntityLook.plate_color(entity, is_hero, hunt_color)
	if not is_hero and plate_style != EntityLook.PLATE_NONE and plates_mode != Settings.PLATES_ON:
		var threat := plate_style == EntityLook.PLATE_BOSS or plate_color == EntityLook.PLATE_HOSTILE \
				or (entity != null and entity.is_structure())
		if plates_mode == Settings.PLATES_OFF or not threat:
			plate_style = EntityLook.PLATE_NONE
	plate_dashed = EntityLook.plate_dashed(entity)
	_plate_tex = EntityLook.plate_texture(plate_style, plate_color, plate_dashed) if alive else null
	if _under != null:
		_under.visible = _dissolve_material == null
		_under.queue_redraw()


# A dead view loses its plate and shadow.
func _refresh_under_hidden() -> void:
	_plate_tex = null
	if not alive:
		_shadow_tex = null
	if _under != null:
		_under.queue_redraw()


func _draw_under() -> void:
	if _shadow_tex != null:
		_under.draw_texture(_shadow_tex, EntityLook.shadow_offset(_shadow_floats))
	if _plate_tex != null:
		_under.draw_texture(_plate_tex, EntityLook.plate_offset())


# The auras behind the sprite: the aura texture centred on the cell, on whole pixels, faded by its alpha.
func _draw_auras() -> void:
	var tex := aura_texture()
	if tex == null:
		return
	# A skin texture drawn for DD's 32-px cell is drawn over the whole 128-px cell (its texels ×4).
	var rect := Rect2(-Vector2(AURA_SIZE, AURA_SIZE) / 2.0, Vector2(AURA_SIZE, AURA_SIZE))
	for tag: StringName in _aura_alpha:
		var alpha: float = _aura_alpha[tag]
		if alpha <= 0.0:
			continue
		_auras.draw_texture_rect(tex, rect, false, Color(1.0, 1.0, 1.0, alpha))


static func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


static func _running(tween: Tween) -> bool:
	return tween != null and tween.is_valid() and tween.is_running()
