class_name WorldView
extends Node2D
## The world root of the hunt (GDD §15.1, §17, §18.7, §18.8; §18.4 DungeonView → WorldView): the World layer at the
## camera's zoom 0.5 (the terrain's TileMapLayers, the remains, the entity views, the casts' glow, the fog, the biome
## and corruption tint, the camera rig) and the World-overlays CanvasLayer (layer 1) holding the cell overlays, the
## enemy bars, the floating texts and the overlay particles, which follows the camera's position but not its zoom
## (its offset is set from the camera every time it moves), so it draws in canvas pixels (a 64-px cell, Grid). Root
## of scenes/world/world_view.tscn, instanced by world.tscn as World.
##
## It draws the island and whatever the replay tells its views; it never changes game state.
##
## **Lazy views** (GDD §18.8): an entity has a view only while it stands within Chebyshev [constant LAZY_NEAR] of the
## camera's centre cell; one beyond [constant LAZY_FAR] loses it; at most [constant MAX_LIVE_VIEWS] live at once (the
## nearest win). Freed views go back to a pool and are set up again for the next entity (EntityView.recycle). The
## views made this way are announced with [signal view_adopted] and the freed ones with [signal view_released], so the
## replay adopts and forgets them as it does the views its SPAWN events make. A view is made as its entity stands in
## the simulation (its fog rule, look and HP), so it never shows a future it could not see: anything within the hero's
## sight is far inside LAZY_NEAR.
##
## **Tint** (GDD §16.8, §15.1): the World's CanvasModulate is the biome tint under the hero (eased over
## [constant TINT_EASE] when it changes) times the corruption tint (+5 % toward the hunt boss's colour a stage above 1,
## eased over 1.5 s). The fog compensates it.
##
## **Effects kept from DD**: the hit-stop holds the views, the world springs and the particles ([method set_held]);
## the bosses' and champions' ki and the loot aura and its flare (BossKi, LootAura) under the views; the casts' glow
## (CastGlow: GDD §17.7's short additive light; DD's WorldLight waits); the remains decals (RemainsLayer; DD's
## BloodView waits); the void curtain (the Scroll of Recall's fade, GDD §4.11). Particles are thrown in DD's units
## (world px ÷ 4) on PixelBursts scaled ×4 in the world layer and ×2 in the overlays (GDD §16.1).

## Emitted by rebuild once the terrain, the fog and the camera belong to the new map.
signal floor_rebuilt(floor_index: int)
## The screen reached void (fade_to_void returns this signal).
signal void_reached
## BE: a view was made lazily for entity [param id] (the camera came near it): the replay adopts it.
signal view_adopted(id: int)
## BE: the view of entity [param id] was freed lazily (the camera went away) or recycled: the replay forgets it.
signal view_released(id: int)

## World pixels per cell (Grid.CELL).
const CELL_SIZE := Grid.CELL
## The "no cell" value of mouse_cell and of the overlays (the same as RunQueries.NO_CELL).
const NO_CELL := Vector2i(-1, -1)
## [method fly_target]'s "no target" (no HUD lends one).
const NO_TARGET := Vector2(-1.0, -1.0)
## A cast's glow reaches this many cells past its area's farthest cell.
const CAST_LIGHT_REACH := 1.5
## A champion's ki aura, this share of a boss's.
const CHAMPION_KI_RATE := 0.35
## A good drop's ki aura, this share of a boss's by its tier (LootAura.TIER_*).
const LOOT_KI_RATES: Array[float] = [0.0, 0.35, 0.5, 0.65, 0.8]
## The champion's aura colour (GDD §11.8: a slow gold aura).
const CHAMPION_COLOR := WorldLight.CHAMPION_COLOR
## Lazy views (GDD §18.8): made within this Chebyshev distance of the camera's centre cell, freed beyond the far one,
## at most this many live.
const LAZY_NEAR := 14
const LAZY_FAR := 18
const MAX_LIVE_VIEWS := 80
## Between reconciliations no view is made this close to the hero (its field of view is 6).
const PLAY_GUARD := 8
## The biome tint eases over this many seconds when the hero crosses into another biome; the corruption tint over
## CORRUPTION_EASE (GDD §16.8: 1.5 s) by CORRUPTION_STEP a stage above 1.
const TINT_EASE := 1.0
const CORRUPTION_EASE := 1.5
const CORRUPTION_STEP := 0.05
## DD's world pixels per DD unit (particles are thrown in DD's units, GDD §16.1).
const DD_UNIT := 4.0

const _VIEW_SCENE := preload("res://scenes/world/entity_view.tscn")
const _WIPE_SHADER := preload("res://scripts/view/fx/screen_wipe.gdshader")

var _run: RunSession = null
var _floor: WorldMap = null
var _storm: BossStorm = null
var _backdrop: BossBackdrop = null
var _views: Array[EntityView] = []
var _by_id: Dictionary = {}
var _pool: Array[EntityView] = []
var _hero_view: EntityView = null
var _timings: VisualTimings = null
var _curtain_tween: Tween = null
var _held: bool = false
var _fly_targets: Callable = Callable()
var _wipe: ShaderMaterial = null
var _glints: Dictionary = {}
var _blood_level: int = Settings.BLOOD_FULL
var _hunt_color: Color = Color("#3BA7B5")
# Lazy views: the camera cell of the last pass (a pass runs when it changes) and whether one is asked for.
var _lazy_cell: Vector2i = Vector2i(-99999, -99999)
var _lazy_dirty: bool = true
var _lazy_enabled: bool = true
# The tint: the biome tint and the corruption tint shown and their targets.
var _biome_tint: Color = Color.WHITE
var _biome_goal: Color = Color.WHITE
var _corruption_tint: Color = Color.WHITE
var _corruption_goal: Color = Color.WHITE
# Gate C: the victory's wash (wash_corruption): the corruption tint stays white once washed, and the wash's tween.
var _washed: bool = false
var _wash_tween: Tween = null
var _round_index: int = 0

@onready var _terrain: TerrainLayers = %Terrain
@onready var _remains: RemainsLayer = %Remains
@onready var _entities: Node2D = %Entities
@onready var _fog: FogLayer = %Fog
@onready var _tint: CanvasModulate = %BiomeTint
@onready var _camera: CameraRig = %Camera
@onready var _overlay_layer: CanvasLayer = %Overlays
@onready var _overlays: CellOverlays = %CellOverlays
@onready var _bars: EntityBars = %EntityBars
@onready var _fx: FxLayer = %Fx
@onready var _curtain: ColorRect = %Curtain
@onready var _screen_fx: ScreenFx = %ScreenFx
@onready var _bursts: PixelBurst = %Bursts
@onready var _glow: CastGlow = %Glow
@onready var _aura: LootAura = %LootAura
@onready var _loot_bursts: PixelBurst = %LootBursts
@onready var _aura_bursts: PixelBurst = %AuraBursts
var _boss_ki: BossKi = BossKi.new()


func _ready() -> void:
	# Gate C (GDD §18.1): the 128-px sprites and terrain are imported with mipmaps, so the 2:1 minification at UI factor
	# ×1 (zoom 0.5) reads clean instead of dropping texels; at ×2 and above the full-size level draws, as Nearest.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_aura.set_bursts(_loot_bursts)
	_timings = _fx.timings()
	_screen_fx.set_timings(_timings)
	_bars.bind(self)
	_fx.timings_changed.connect(set_timings)
	_curtain.color = UiPalette.VOID
	_curtain.modulate.a = 0.0
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe = ShaderMaterial.new()
	_wipe.shader = _WIPE_SHADER
	_curtain.material = _wipe
	_camera.framed.connect(_on_camera_framed)
	_apply_settings()
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	_storm = BossStorm.new()
	_storm.name = "BossStorm"
	add_child(_storm)
	_storm.bind(self)
	_backdrop = BossBackdrop.new()
	_backdrop.name = "BossBackdrop"
	add_child(_backdrop)
	_backdrop.bind(self)
	_on_camera_framed(_camera.position)


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.disconnect(_on_setting_changed)
	if _held:
		UiSpring.world_held = false
	UiSpring.world_rate = 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The pooled views are out of the tree: they go with the world.
		for view: EntityView in _pool:
			if is_instance_valid(view):
				view.free()
		_pool.clear()


## Keeps the run whose map and entities the views read their looks from. WorldScene calls it after start(), before the
## opening batch plays. A hunt's boss colour becomes the plates' of its structures.
func bind(run: RunSession) -> void:
	_run = run
	# Lazy views on the island; a bare arena run (the engine tests) keeps DD's views made by SPAWN events only.
	_lazy_enabled = run is WorldSession
	var hunt := run as WorldSession
	if hunt != null and hunt.boss_def != null:
		_hunt_color = hunt.boss_def.color


## The run bound (null before bind).
func bound_run() -> RunSession:
	return _run


## The hunt boss's colour (its structures' plates and dashed rims).
func hunt_color() -> Color:
	return _hunt_color


## Builds the terrain and the fog of [param dfloor], frees every entity view, sets the tint, then emits
## floor_rebuilt. The views come from the lazy pass and from SPAWN events, never from here.
func rebuild(dfloor: WorldMap) -> void:
	_floor = dfloor
	_clear_views()
	_terrain.build(dfloor)
	_remains.clear()
	_fog.build(dfloor)
	_overlays.clear_all()
	_overlays.set_floor(dfloor)
	_fx.clear()
	_bursts.clear()
	_loot_bursts.clear()
	_aura_bursts.clear()
	_glow.clear()
	_boss_ki.reset()
	_camera.set_map_size(map_rect().size)
	_lazy_cell = Vector2i(-99999, -99999)
	_lazy_dirty = true
	apply_biome_tint(true)
	_bars.refresh()
	floor_rebuilt.emit(dfloor.index if dfloor != null else -1)


## Redraws the terrain of [param dfloor] (the views, the fog and the camera stay).
func redraw_terrain(dfloor: WorldMap) -> void:
	if dfloor == null:
		return
	_floor = dfloor
	_terrain.build(dfloor)


## Sets the World tint's goal: the hero's biome's ambient tint times the corruption tint of the hunt's stage
## ([param at_once]: shown at once, a rebuild; else eased).
func apply_biome_tint(at_once: bool = false) -> void:
	var tint := Color.WHITE
	if _floor != null:
		var biome: BiomeDef = null
		var hero := _run.player if _run != null else null
		if hero != null and _floor.in_bounds(hero.cell):
			biome = _floor.biome_at(hero.cell)
		if biome == null and not _floor.biomes.is_empty():
			biome = _floor.biomes[0]
		if biome != null:
			tint = biome.ambient_tint
	_biome_goal = tint
	_corruption_goal = Color.WHITE if _washed else corruption_tint()
	if at_once:
		_biome_tint = _biome_goal
		_corruption_tint = _corruption_goal
	_show_tint()


## The corruption tint of the hunt's stage now (GDD §16.8: +5 % toward the boss's colour a stage above 1); white
## outside a hunt.
func corruption_tint() -> Color:
	var hunt := _run as WorldSession
	if hunt == null or hunt.clock == null:
		return Color.WHITE
	return Color.WHITE.lerp(_hunt_color, CORRUPTION_STEP * maxf(0.0, float(hunt.clock.stage - 1)))


## Gate C (GDD §16.10 Victory, C5's Endings): the corruption tint washes away to white over [param seconds] (QUAD
## out; 0 at once) and stays white for the rest of the scene.
func wash_corruption(seconds: float) -> void:
	_washed = true
	_corruption_goal = Color.WHITE
	if _wash_tween != null and _wash_tween.is_valid():
		_wash_tween.kill()
	_wash_tween = null
	if seconds <= 0.0 or not is_inside_tree():
		_corruption_tint = Color.WHITE
		_show_tint()
		return
	var from := _corruption_tint
	_wash_tween = create_tween()
	_wash_tween.tween_method(_wash_step.bind(from), 0.0, 1.0, seconds).set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)


## Gate C: whether the corruption tint was washed away (the victory).
func is_corruption_washed() -> bool:
	return _washed


func _wash_step(share: float, from: Color) -> void:
	_corruption_tint = from.lerp(Color.WHITE, share)
	_show_tint()


## The World tint shown now (biome × corruption).
func world_tint() -> Color:
	return _tint.color if _tint != null else Color.WHITE


## The world position of [param c]'s centre.
func cell_to_world(c: Vector2i) -> Vector2:
	return Grid.cell_center(c)


## The cell containing the world position [param p].
func world_to_cell(p: Vector2) -> Vector2i:
	return Grid.cell_of(p)


## The world position of [param c]'s centre (static).
static func cell_center(c: Vector2i) -> Vector2:
	return Grid.cell_center(c)


## The cell containing world position [param p] (static).
static func cell_of(p: Vector2) -> Vector2i:
	return Grid.cell_of(p)


## BE: the overlay position (canvas pixels before the camera's offset) of [param c]'s centre: where the overlays,
## the floating texts and the overlay particles put it.
func cell_to_overlay(c: Vector2i) -> Vector2:
	return Grid.overlay_center(c)


## BE: the overlay position of world point [param p].
func world_to_overlay(p: Vector2) -> Vector2:
	return Grid.to_overlay(p)


## BE: the point particles are thrown from for [param c]'s centre, in DD's units (world px ÷ 4: the PixelBursts are
## scaled ×4 in the world and ×2 in the overlays).
static func burst_point(c: Vector2i) -> Vector2:
	return Grid.cell_center(c) / DD_UNIT


## The cell under the pointer, or NO_CELL off the map.
func mouse_cell() -> Vector2i:
	if _floor == null or not is_inside_tree():
		return NO_CELL
	var c := world_to_cell(get_global_mouse_position())
	return c if _floor.in_bounds(c) else NO_CELL


## The view of entity [param id], or null.
func view_of(id: int) -> EntityView:
	var view: EntityView = _by_id.get(id)
	return view if view != null and is_instance_valid(view) else null


## The id of the entity the screen shows in [param cell] (a living combatant first, else a blocker or an interactable),
## 0 when the screen shows the cell free.
func displayed_occupant(cell: Vector2i) -> int:
	var best_id := 0
	var best_rank := 99
	for view: EntityView in _views:
		if view.cell != cell or view.fog_hidden or not view.alive or view.target_alpha() <= 0.0:
			continue
		var rank := 99
		if view.has_stats:
			rank = 0
		elif view.blocks or view.interact != Enums.InteractKind.NONE:
			rank = 1
		if rank < best_rank:
			best_rank = rank
			best_id = view.entity_id
	return best_id


## Creates the view of [param entity] at [param at_cell] (from the pool, else a new entity_view.tscn), or returns the
## existing one. The replay calls it on SPAWN; the lazy pass for what the camera nears. The hero's view becomes the
## camera's target (with a snap). Nothing for an entity beyond LAZY_FAR of the camera (its view would be freed at the
## next pass); null then.
func spawn_view(entity: Entity, at_cell: Vector2i) -> EntityView:
	if entity == null:
		return null
	var existing := view_of(entity.id)
	if existing != null:
		return existing
	var hero := _run != null and entity == _run.player
	if not hero and _lazy_enabled and _floor != null and is_inside_tree() \
			and Grid.chebyshev(at_cell, camera_cell()) > LAZY_FAR:
		return null
	var view: EntityView = _pool.pop_back() if not _pool.is_empty() else null
	if view == null:
		view = _VIEW_SCENE.instantiate() as EntityView
	view.timings = _timings
	view.hunt_color = _hunt_color
	view.name = "Entity%d" % entity.id
	if view.get_parent() == null:
		_entities.add_child(view)
	view.visible = true
	view.setup(entity, at_cell, cell_to_world(at_cell))
	if not view.display_changed.is_connected(_bars.refresh):
		view.display_changed.connect(_bars.refresh)
	_views.append(view)
	_by_id[entity.id] = view
	if view.is_hero:
		_hero_view = view
		_camera.follow(view)
	var glint_period := UiMotion.glint_period(pile_rarity(entity.id))
	if glint_period > 0.0:
		_glints[entity.id] = glint_period
	_track_aura(entity.id)
	_bars.refresh()
	return view


## The drawing a DD stairs or exit entity wore in its floor's biome; BE's island has none (always null).
static func biome_look(_entity: Entity, _dfloor: WorldMap) -> Texture2D:
	return null


## A death's remains (GDD §16.4): the decal of [param body] (its family) on the view of [param id]'s cell, when the
## view exists; the entity's template may name its own. Returns whether a decal was laid.
func add_remains(id: int, body: StringName = &"", element: StringName = &"") -> bool:
	var view := view_of(id)
	if view == null or _floor == null:
		return false
	var entity := _run.registry.find_any(id) if _run != null and _run.registry != null else null
	var template: EntityTemplate = entity.template if entity != null else null
	_remains.add(view.cell, RemainsLayer.kind_for(body, element, template), _current_round(), \
			template.remains if template != null else null)
	return true


## The remains decals (tests).
func remains() -> RemainsLayer:
	return _remains


## A hit's matter on the view of [param id] (the replay calls it only where the player sees the victim): its body's
## burst on the overlay particles along [param direction] (a crit ×1.5, a tick ×0.5). DD's lasting blood (BloodView)
## waits (GDD §17.7); [param share] and [param droplets] are kept for its return.
func bleed(id: int, body: StringName, direction: Vector2, _share: float, crit: bool, tick: bool,
		droplets: bool) -> void:
	var view := view_of(id)
	if view == null or _floor == null or not droplets:
		return
	var burst_id: StringName = ReplayBursts.HITS.get(body, ReplayBursts.BLOOD)
	if not ReplayBursts.is_matter(burst_id):
		return
	var amount := ReplayBursts.CRIT_AMOUNT if crit else 1.0
	if tick:
		amount = ReplayBursts.TICK_AMOUNT
	_bursts.emit(burst_for(ReplayBursts.LIGHT_BURSTS[burst_id]), burst_point(view.cell), direction, Color.WHITE,
			amount)


## The burst the Blood setting lets [param burst_id] be: at Off a vanishing death's red or green chunks fall as dust.
func burst_for(burst_id: StringName) -> StringName:
	if _blood_level == Settings.BLOOD_OFF and ReplayBursts.BLEEDING_DEATHS.has(burst_id):
		return ReplayBursts.DUST
	return burst_id


## The Blood setting in use (Settings.BLOOD_*).
func blood_level() -> int:
	return _blood_level


## Frees the view of [param id] (DESPAWN, a vanishing DEATH): it leaves the tree at once and goes to the pool.
func free_view(id: int) -> void:
	_release(id, false)


## Every live view, in creation order (a copy).
func views() -> Array[EntityView]:
	return _views.duplicate()


## The live views without a copy, for the drawers of the world view (EntityBars): never modify it.
func view_array() -> Array[EntityView]:
	return _views


## The player's view (the camera target), or null before its SPAWN.
func hero_view() -> EntityView:
	return _hero_view if _hero_view != null and is_instance_valid(_hero_view) else null


## The terrain layers.
func terrain() -> TerrainLayers:
	return _terrain


## The fog of war (the replay cross-fades it).
func fog() -> FogLayer:
	return _fog


## The cell overlays on the World-overlays layer.
func overlays() -> CellOverlays:
	return _overlays


## The World-overlays CanvasLayer (its offset follows the camera).
func overlay_layer() -> CanvasLayer:
	return _overlay_layer


## The floating texts, projectiles and blast bursts (driven by the replay).
func fx() -> FxLayer:
	return _fx


## The enemy HP bars and status badges.
func bars() -> EntityBars:
	return _bars


## The camera rig.
func camera() -> CameraRig:
	return _camera


## The screen effects over the map: the hero's damage band and the low-health vignette.
func screen_fx() -> ScreenFx:
	return _screen_fx


## The casts' glow (GDD §17.7).
func glow() -> CastGlow:
	return _glow


## The hit-stop holds the picture: while [param on], the entity views (walks, lunges, recoils, flashes, fades, idle,
## hover springs) and the missiles in flight do not advance; the camera's shake, the floating texts, the fog and the
## screen effects go on.
func set_held(on: bool) -> void:
	if on == _held:
		return
	_held = on
	_entities.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_fx.set_held(on)
	_bursts.set_held(on)
	_loot_bursts.set_held(on)
	_aura_bursts.set_held(on)
	UiSpring.world_held = on


## Whether the hit-stop holds the picture now.
func is_held() -> bool:
	return _held


## The particles over the map (the replay's bursts, the flights to the HUD), in DD units on a ×2 node.
func bursts() -> PixelBurst:
	return _bursts


## The HUD lends its flight targets: [param source] is func(kind: StringName) -> Vector2 (Hud.fly_target).
func set_fly_targets(source: Callable) -> void:
	_fly_targets = source


## The canvas point a flight of [param kind] (&"gold", &"bag", &"xp") lands on; [constant NO_TARGET] without a HUD.
func fly_target(kind: StringName) -> Vector2:
	if not _fly_targets.is_valid():
		return NO_TARGET
	var point: Variant = _fly_targets.call(kind)
	return point if point is Vector2 else NO_TARGET


## A fire, lightning or holy cast lights its area (GDD §17.7): a short additive glow round [param cell] reaching
## [param radius_cells] cells, fading over [param duration]. Never with Reduce flashing. Returns whether it glowed.
func flash_light(cell: Vector2i, element: StringName, radius_cells: float, duration: float) -> bool:
	if EntityView.reduce_flashing:
		return false
	return _glow.flash(cell_center(cell), element, maxf(radius_cells, 1.0) * CELL_SIZE, duration)


## Where the nearest loot is counted from: the hero's view, else the middle of the screen.
func light_centre() -> Vector2:
	var hero := hero_view()
	if hero != null:
		return hero.position
	if not is_inside_tree():
		return map_rect().get_center()
	return get_viewport().get_canvas_transform().affine_inverse() * (get_viewport().get_visible_rect().size / 2.0)


func _process(delta: float) -> void:
	var hero := hero_view()
	if hero != null:
		EntityView.hero_position = hero.global_position
	update_lazy(false, false)
	update_boss_aura(delta)
	update_aura(delta)
	_sweep_glints()
	_ease_tint(delta)


# --- Lazy views (GDD §18.8) -----------------------------------------------------------------------------------------


## BE: the cell at the centre of what the camera shows (the hero's while its view does not exist yet).
func camera_cell() -> Vector2i:
	if not is_inside_tree() or (hero_view() == null and _run != null and _run.player != null):
		var hero := _run.player if _run != null else null
		return hero.cell if hero != null else Vector2i.ZERO
	# From the camera node itself (its top-left anchor and zoom), not the viewport's canvas transform, which takes the
	# camera's new place only on its next update (a snap after a Recall would otherwise pass over the old place).
	var half := get_viewport().get_visible_rect().size / 2.0 / maxf(_camera.zoom.x, 0.01)
	return cell_of(_camera.position + half)


## BE: runs the lazy pass when the camera's centre cell changed or one was asked for ([method refresh_lazy]): makes the
## missing views within LAZY_NEAR (nearest first, up to MAX_LIVE_VIEWS) and frees those beyond LAZY_FAR (the hero's
## never). Between reconciliations ([param settled] false: a batch may be playing) it makes no view within
## [constant PLAY_GUARD] of the hero, so a creature summoned this round never shows before its SPAWN plays; the pass at
## each reconciliation (the screen then shows the simulation) makes them all. Returns whether it ran.
func update_lazy(force: bool = false, settled: bool = true) -> bool:
	if _run == null or _floor == null or not _lazy_enabled:
		return false
	var centre := camera_cell()
	if not force and not _lazy_dirty and centre == _lazy_cell:
		return false
	_lazy_cell = centre
	_lazy_dirty = false
	for view: EntityView in _views.duplicate():
		if view.is_hero:
			continue
		if Grid.chebyshev(view.cell, centre) > LAZY_FAR:
			_release(view.entity_id, true)
	var candidates: Array[Entity] = []
	var hero_cell := _run.player.cell if _run.player != null else centre
	if _floor.occupancy != null:
		for e: Entity in _floor.occupancy.within(centre, LAZY_NEAR):
			if e == null or e.life == Enums.LifeState.REMOVED or _by_id.has(e.id) or e == _run.player:
				continue
			if Grid.chebyshev(e.cell, centre) > LAZY_NEAR:
				continue
			if not settled and Grid.chebyshev(e.cell, hero_cell) <= PLAY_GUARD:
				continue
			candidates.append(e)
	if candidates.is_empty():
		return true
	candidates.sort_custom(func(a: Entity, b: Entity) -> bool:
		var da := Grid.chebyshev(a.cell, centre)
		var db := Grid.chebyshev(b.cell, centre)
		return da < db or (da == db and a.id < b.id))
	for e: Entity in candidates:
		if _views.size() >= MAX_LIVE_VIEWS:
			break
		var view := spawn_view(e, e.cell)
		if view == null:
			continue
		_reconcile_view(view, e)
		view_adopted.emit(e.id)
	return true


## BE: asks for a lazy pass at the next frame (a rebuild, an entity moved far: reconcile).
func refresh_lazy() -> void:
	_lazy_dirty = true


## BE: whether views are made lazily (tests that place views by hand turn it off).
func set_lazy(on: bool) -> void:
	_lazy_enabled = on


## BE: the live views (tests).
func live_view_count() -> int:
	return _views.size()


## BE: the views waiting in the pool (tests).
func pool_size() -> int:
	return _pool.size()


# Frees the view of [param id]: it leaves the tree and goes back to the pool (view_released tells the replay to forget
# it); [param _lazily]: the camera went away rather than a DESPAWN or a death.
func _release(id: int, _lazily: bool) -> void:
	var view: EntityView = _by_id.get(id)
	_by_id.erase(id)
	_glints.erase(id)
	_aura.remove(id)
	if view == null:
		return
	_views.erase(view)
	if view == _hero_view:
		_hero_view = null
	if is_instance_valid(view):
		if view.display_changed.is_connected(_bars.refresh):
			view.display_changed.disconnect(_bars.refresh)
		if view.get_parent() != null:
			view.get_parent().remove_child(view)
		if _pool.size() < MAX_LIVE_VIEWS and not view.is_queued_for_deletion():
			view.recycle()
			_pool.append(view)
		else:
			view.queue_free()
	_bars.refresh()
	view_released.emit(id)


# --- Auras ----------------------------------------------------------------------------------------------------------


## The bosses whose aura rises now (BossKi.emitter each, in DD units): every living boss the player sees.
func boss_emitters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null:
		return out
	for view: EntityView in _views:
		if view.is_boss and view.boss_aura_shown() and _sees(view):
			out.append(BossKi.emitter(view.position / DD_UNIT, view.boss_aura_color, view.aura_points()))
	return out


## Steps the bosses', champions' and good drops' ki aura [param delta] seconds on (its _process; tests step it).
## Returns the particles thrown.
func update_boss_aura(delta: float) -> int:
	var emitters := boss_emitters()
	emitters.append_array(champion_emitters())
	emitters.append_array(loot_emitters())
	return _boss_ki.advance(delta, _aura_bursts, emitters)


## Every living champion the player sees throws a lesser ki aura in gold (GDD §11.8).
func champion_emitters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null:
		return out
	for view: EntityView in _views:
		if view.is_champion and not view.is_boss and view.alive and _sees(view):
			out.append(BossKi.emitter(view.position / DD_UNIT, CHAMPION_COLOR, view.aura_points(), CHAMPION_KI_RATE))
	return out


## Every pile of Uncommon or better in view throws a calm ki aura in its best item's rarity colour.
func loot_emitters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null or _run == null or _run.game == null or _run.game.rarity == null:
		return out
	for view: EntityView in _views:
		if not view.is_pile_view() or not _sees(view):
			continue
		var tier := LootAura.tier_of(pile_rarity(view.entity_id))
		if tier == LootAura.TIER_NONE:
			continue
		out.append(BossKi.emitter(view.position / DD_UNIT, _run.game.rarity.color_for(pile_rarity(view.entity_id)),
				view.aura_points(), LOOT_KI_RATES[tier]))
	return out


## Seeds the bosses' aura, its particles and its outline points' picks (tests and captures).
func set_aura_seed(value: int) -> void:
	_aura_bursts.set_seed(value)
	_boss_ki.set_seed(value)


## The particles of the bosses' aura (under the entity views).
func aura_bursts() -> PixelBurst:
	return _aura_bursts


# Whether the player sees [param view] now: shown, alive and on a visible cell.
func _sees(view: EntityView) -> bool:
	return view.alive and not view.fog_hidden and _floor.is_visible(view.cell)


## The rarity colour of the best item on the pile of entity [param id] when it is Rare or better, else transparent.
func rare_pile_color(id: int) -> Color:
	var none := Color(0.0, 0.0, 0.0, 0.0)
	if _run == null or _run.registry == null:
		return none
	var best := pile_rarity(id)
	if best < Enums.Rarity.RARE or _run.game == null or _run.game.rarity == null:
		return none
	return _run.game.rarity.color_for(best)


## The rarity (Enums.Rarity) of the best item, gold aside, on the pile of entity [param id]; -1 for none.
func pile_rarity(id: int) -> int:
	if _run == null or _run.registry == null:
		return -1
	var e := _run.registry.find_any(id)
	if e == null or not e.is_pile():
		return -1
	var best := -1
	for stack: ItemStack in e.pile:
		if stack != null and stack.def != null and not stack.def.is_currency:
			best = maxi(best, stack.def.rarity)
	return best


## The glint's period of each Rare-or-better pile shown ({entity id: seconds}).
func pile_glints() -> Dictionary:
	return _glints.duplicate()


func _refresh_glints() -> void:
	_glints.clear()
	for view: EntityView in _views:
		var period := UiMotion.glint_period(pile_rarity(view.entity_id))
		if period > 0.0:
			_glints[view.entity_id] = period
		else:
			view.set_glint(-1.0)
		_track_aura(view.entity_id)


## The loot aura drawn under the entities (scaled ×4: it draws in DD's units).
func loot_aura() -> LootAura:
	return _aura


## The particles under the entities (the aura's motes and the flare's ring).
func loot_bursts() -> PixelBurst:
	return _loot_bursts


## The flare of the pile [param id] as it first comes into view. Returns false when the pile has no Rare-or-better
## aura or the fog does not show its cell in view.
func flare_loot(id: int) -> bool:
	var view := view_of(id)
	if view == null or _floor == null:
		return false
	_track_aura(id)
	if not _fog.is_shown_visible(view.cell):
		return false
	return _aura.flare(id)


## Feeds the loot aura, [param delta] seconds on (its _process; tests step it).
func update_aura(delta: float) -> void:
	_aura.set_still(EntityView.reduce_flashing or UiMotion.motion_held)
	for id: int in _aura.ids():
		_aura.set_state(id, _aura_state(view_of(id)))
	_aura.advance(delta)


func _track_aura(id: int) -> void:
	var view := view_of(id)
	var rarity := pile_rarity(id)
	if view == null or LootAura.tier_of(rarity) == LootAura.TIER_NONE or _run == null or _run.game == null \
			or _run.game.rarity == null:
		_aura.remove(id)
		return
	_aura.put(id, view.cell, rarity, _run.game.rarity.color_for(rarity))


func _aura_state(view: EntityView) -> int:
	if view == null or _floor == null or not view.visible or view.fog_hidden or view.target_alpha() <= 0.0 \
			or not _fog.is_shown_explored(view.cell):
		return LootAura.STATE_HIDDEN
	return LootAura.STATE_IN_VIEW if _fog.is_shown_visible(view.cell) else LootAura.STATE_REMEMBERED


func _sweep_glints() -> void:
	if _glints.is_empty() or _floor == null:
		return
	var now := UiMotion.now()
	for id: int in _glints:
		var view := view_of(id)
		if view == null:
			continue
		var sweep := -1.0
		if _sees(view):
			sweep = UiMotion.sweep_at(now, float(_glints[id]), UiMotion.GLINT_SWEEP, float(id % 97) * 0.37)
		view.set_glint(sweep)


## The map shown (null before the first rebuild).
func current_floor() -> WorldMap:
	return _floor


## DD's boss-floor storm (idle on the island: its BossRoom is DD's).
func storm() -> BossStorm:
	return _storm


## DD's boss-floor backdrop (idle on the island).
func backdrop() -> BossBackdrop:
	return _backdrop


## The durations the views, the effects and the camera use.
func set_timings(visual_timings: VisualTimings) -> void:
	if visual_timings == null:
		return
	_timings = visual_timings
	_fx.set_timings(visual_timings)
	_camera.set_timings(visual_timings)
	_screen_fx.set_timings(visual_timings)
	for view: EntityView in _views:
		view.timings = visual_timings


## The durations in use.
func timings() -> VisualTimings:
	return _timings


## The map's extent in world pixels.
func map_rect() -> Rect2:
	if _floor == null:
		return Rect2()
	return Rect2(0.0, 0.0, _floor.width * CELL_SIZE, _floor.height * CELL_SIZE)


## [param cell]'s rect in canvas coordinates: the anchor of world tooltips, the target card and the edge arrows (a
## 64-px square at the world's zoom).
func cell_canvas_rect(cell: Vector2i) -> Rect2:
	var world_rect := Rect2(cell.x * CELL_SIZE, cell.y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	if not is_inside_tree():
		return Rect2(world_rect.position * Grid.ZOOM, world_rect.size * Grid.ZOOM)
	var canvas_rect := get_viewport().get_canvas_transform() * world_rect
	return Rect2(canvas_rect.position.round(), canvas_rect.size.round())


## Fades the world and its overlays to void over [param duration] (the Recall's fade, GDD §4.11); the returned signal
## fires once the screen is void, on a later frame. A [param duration] of 0 or less makes the void opaque at once.
func fade_to_void(duration: float) -> Signal:
	_kill_curtain()
	_curtain.visible = true
	_aim_wipe(false)
	if duration <= 0.0 or not is_inside_tree():
		_curtain.modulate.a = 1.0
		if is_inside_tree():
			_curtain_tween = create_tween()
			_curtain_tween.tween_callback(_on_void_reached)
		return void_reached
	_curtain_tween = create_tween()
	_curtain_tween.tween_property(_curtain, ^"modulate:a", 1.0, duration).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_curtain_tween.tween_callback(_on_void_reached)
	return void_reached


## Fades the world back in over [param duration].
func fade_from_void(duration: float) -> void:
	_kill_curtain()
	_aim_wipe(true)
	if duration <= 0.0 or not is_inside_tree():
		_curtain.modulate.a = 0.0
		_curtain.visible = false
		return
	_curtain.visible = true
	_curtain_tween = create_tween()
	_curtain_tween.tween_property(_curtain, ^"modulate:a", 0.0, duration).set_trans(Tween.TRANS_LINEAR) \
			.set_ease(Tween.EASE_IN_OUT)
	_curtain_tween.tween_callback(_hide_curtain)


## How opaque the void curtain is (0 = the world shows).
func void_amount() -> float:
	return _curtain.modulate.a if _curtain.visible else 0.0


## The curtain's wipe (tests read its parameters).
func curtain_wipe() -> ShaderMaterial:
	return _wipe


func _aim_wipe(reveal: bool) -> void:
	if _wipe == null:
		return
	var origin := Vector2(-1.0, -1.0)
	var hero := hero_view()
	if hero != null and is_inside_tree():
		origin = (get_viewport().get_canvas_transform() * hero.position).round()
	_wipe.set_shader_parameter(&"origin", origin)
	_wipe.set_shader_parameter(&"reveal", reveal)
	_wipe.set_shader_parameter(&"rect_size", _curtain.size if _curtain.size != Vector2.ZERO
			else (get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(960.0, 540.0)))


## Snaps every view to the simulation: cell, HP, conditions, look, fog visibility (the replay calls it after a batch's
## last beat). A view whose entity was removed without its DESPAWN is freed (with a warning). It also runs the lazy
## pass, expires the remains and sets the tint's goal.
func reconcile() -> void:
	if _run == null:
		return
	_round_index = _current_round()
	if _floor != null and not _fog.is_fading():
		_fog.fade_to_current(0.0)
	for view: EntityView in _views.duplicate():
		var entity := _run.registry.find_any(view.entity_id) if _run.registry != null else null
		if entity == null:
			continue
		if entity.life == Enums.LifeState.REMOVED:
			if entity != _run.player:
				push_warning("WorldView.reconcile: entity %d was removed without its DESPAWN; its view is freed."
						% view.entity_id)
				free_view(view.entity_id)
			continue
		_reconcile_view(view, entity)
	_refresh_glints()
	_overlays.refresh_grid()
	_bars.refresh()
	_remains.expire(_round_index)
	apply_biome_tint()
	update_lazy(true, true)


func _reconcile_view(view: EntityView, entity: Entity) -> void:
	var desired := cell_to_world(entity.cell)
	if view.target_position() != desired:
		view.snap_to(desired)
	if entity.life == Enums.LifeState.CORPSE and not view.is_corpse:
		view.become_corpse(0.0)
	if entity.stats != null and entity.stats.hp != null:
		view.set_displayed_hp(entity.stats.hp.current, entity.stats.hp.maximum())
	view.set_conditions(EntityView.condition_ids_of(entity))
	view.set_auras(EntityView.aura_tags_of(entity))
	view.refresh_look(entity)
	if entity.seen:
		view.seen = true
	var shown := _fog.is_shown_visible(entity.cell) and not entity.lurking
	view.set_hidden_by_fog(not shown)
	if not view.fog_hidden and view.alive and view.target_alpha() < 1.0 and not view.is_animating():
		view.fade_in(0.0)


func _clear_views() -> void:
	var old := _views.duplicate()
	var ids: Array[int] = []
	for view: EntityView in old:
		ids.append(view.entity_id)
	_views.clear()
	_by_id.clear()
	_glints.clear()
	_aura.clear()
	_hero_view = null
	for view: EntityView in old:
		if is_instance_valid(view):
			if view.get_parent() != null:
				view.get_parent().remove_child(view)
			view.queue_free()
	_bars.refresh()
	for id: int in ids:
		view_released.emit(id)


func _current_round() -> int:
	if _run != null and _run.turns != null:
		return _run.turns.round_index
	return _round_index


# The overlays follow the camera's position but not its zoom (GDD §15.1): their layer's offset is the canvas origin
# (and, while the intro zoom runs, its scale the zoom's share of 0.5, so they stay on their cells).
func _on_camera_framed(top_left: Vector2) -> void:
	if _overlay_layer == null:
		return
	var zoom := _camera.zoom.x if _camera != null else Grid.ZOOM
	var s := zoom / Grid.ZOOM
	_overlay_layer.transform = Transform2D(0.0, Vector2(s, s), 0.0, -top_left * zoom)


func _ease_tint(delta: float) -> void:
	if _biome_tint == _biome_goal and _corruption_tint == _corruption_goal:
		return
	_biome_tint = _step_color(_biome_tint, _biome_goal, delta / TINT_EASE)
	if _wash_tween == null or not _wash_tween.is_valid():
		_corruption_tint = _step_color(_corruption_tint, _corruption_goal, delta / CORRUPTION_EASE)
	_show_tint()


static func _step_color(from: Color, to: Color, share: float) -> Color:
	if share >= 1.0:
		return to
	var next := Color(move_toward(from.r, to.r, share), move_toward(from.g, to.g, share),
			move_toward(from.b, to.b, share), 1.0)
	return next


func _show_tint() -> void:
	var tint := _biome_tint * _corruption_tint
	tint.a = 1.0
	if _tint != null:
		_tint.color = tint
	if _fog != null:
		_fog.set_tint_compensation(tint)


func _on_void_reached() -> void:
	_curtain_tween = null
	void_reached.emit()


func _hide_curtain() -> void:
	_curtain_tween = null
	_curtain.visible = false


func _kill_curtain() -> void:
	if _curtain_tween != null and _curtain_tween.is_valid():
		_curtain_tween.kill()
	_curtain_tween = null


func _apply_settings() -> void:
	_bars.set_always(int(Settings.get_value(Settings.ENEMY_BARS)) == Settings.ENEMY_BARS_ALWAYS)
	_overlays.set_grid_visible(bool(Settings.get_value(Settings.SHOW_GRID)))
	_camera.set_frame_hero(bool(Settings.get_value(Settings.FRAME_HERO)))
	_camera.set_shake_strength(int(Settings.get_value(Settings.SCREEN_SHAKE)))
	EntityView.reduce_flashing = bool(Settings.get_value(Settings.REDUCE_FLASHING))
	EntityView.motion_off = int(Settings.get_value(Settings.MOTION)) == Settings.MOTION_OFF
	EntityView.plates_mode = int(Settings.get_value(Settings.CREATURE_PLATES))
	_fx.numbers_enabled = bool(Settings.get_value(Settings.DAMAGE_NUMBERS))
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	_loot_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	_aura_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	_blood_level = int(Settings.get_value(Settings.BLOOD))
	_screen_fx.set_edge_shade(0.0)
	UiSpring.world_rate = maxf(0.0, float(Settings.get_value(Settings.ANIMATION_SPEED)))


func _on_setting_changed(key: StringName) -> void:
	_apply_settings()
	# Gate C: the Creature plates setting redraws every plate at once.
	if key == Settings.CREATURE_PLATES and _run != null and _run.registry != null:
		for view: EntityView in _views:
			var entity := _run.registry.find_any(view.entity_id)
			if entity != null and entity.life != Enums.LifeState.REMOVED:
				view.refresh_look(entity)
