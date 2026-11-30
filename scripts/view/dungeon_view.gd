class_name DungeonView
extends Node2D
## The world root of the dungeon (ARCHITECTURE §9, §16; UI_DESIGN 2.4, 3.7; DECISIONS T6, G15, G31): the World layer
## (terrain, the blood of the dead (DECISIONS CU32), one EntityView per stable entity id, the fog, the biome
## CanvasModulate, the camera rig) and the World-overlays CanvasLayer (layer 1, follow_viewport) holding the cell overlays, the enemy bars and the floating
## text, so the biome tint never touches them. Root of scenes/world/dungeon_view.tscn, instanced by dungeon.tscn as
## World.
##
## It draws the static floor data and whatever the replay (M12) tells its views; it never changes game state, and views
## are created and freed only by the replayed SPAWN, DESPAWN and DEATH events (T6). It reads its own settings (enemy
## bars, grid, hero framing, screen shake, reduce flashing, floating numbers) and follows Settings.changed. A third
## CanvasLayer (2, %VoidCurtain) holds the floor change's fade to void, above the world and its overlays and below the
## HUD (10). Addition (milestone 20 step 3): %ScreenFx (ScreenFx, a CanvasLayer at 1 after the overlays) draws the
## hero's damage band and the low-health vignette over the map, under the curtain; [method set_held] is the hit-stop.
## Addition (milestone 20 step 4): %Bursts (PixelBurst, in %Fx under the texts) draws the particles the replay throws,
## the flights to the HUD (whose target points the HUD lends through [method set_fly_targets]) and the ambient motes
## over the visible stairs, wall torches and rare piles; it follows the Particles setting and the hit-stop.
## Addition (milestone 20 step 5; DECISIONS JU12, JU13): %Light (WorldLight, between the entity views and the fog)
## lights what the fog shows in view; this view feeds it each frame (the hero's light, the visible wall torches, the
## casts' flashes of [method flash_light], the stairs' and the champions' glows, the nearest 16) and follows the Light
## setting; ScreenFx darkens the map's edges with it. The floor curtain wipes in Bayer dots out of the hero's cell
## (screen_wipe.gdshader) instead of a plain fade; its timing and [method void_amount] are unchanged.
## Addition (milestone 21 step 1; DECISIONS MJ6): the world springs' clock (UiSpring.world_held, world_rate): the
## hit-stop ([method set_held]) holds them and the Animation speed paces them (Fast ×1.5, Instant off).
## Addition (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4): the loot aura. %LootAura (LootAura, the first
## child of %Entities, so every entity view draws over it) glows under every pile of Uncommon or better; this view feeds
## it (the piles and their rarity at spawns and reconciliations, the fog's state of each every frame), adds its loot
## lights to the light's sources, and flares a pile when the replay says it first came into view
## ([method flare_loot]). %LootBursts (a second PixelBurst, after the aura and under the entity views) throws its motes
## and the flare's ring; it follows the Particles setting and the hit-stop as %Bursts does. The ambient loot_glint over
## rare piles (milestone 20 step 4) is replaced by those motes.
## Addition (milestone 21 step 4; DECISIONS MJ5, MJ11; ARCHITECTURE §40.5; UI_DESIGN 33.5): blood that stays, by the
## Blood setting ([method blood_level]). At Full a hit's matter ([method bleed]) flies on %BloodBursts (a third
## PixelBurst after the entity views and under the light and the fog, so the fog hides it with the floor and the
## hit-stop holds it), scaled by the share of health lost; every droplet that lands on an explored floor cell becomes a
## lasting dot of %Blood (never over a wall); a heavy hit splatters the floor behind its victim and the wall it points
## at; a corpse's pool spreads with a gush along its killing blow ([method add_blood]). Light is milestone 20's blood;
## Off throws and leaves none (and clears what lies on the floor).
## Addition (the user's request of 2026-11-14; DECISIONS BL4; ARCHITECTURE §46.4): a floor boss's aura. %AuraBursts (a
## fourth PixelBurst, after %LootBursts and under the entity views, unshaded) raises the slow ki-like flames of every
## living boss the player sees ([method boss_emitters], BossKi) in its theme's colour, behind its sprite; it follows the
## Particles setting and the hit-stop. The boss's light glows in that colour too.

## Proposed: Emitted by rebuild once the terrain, the fog and the camera bounds belong to the new floor (the minimap and
## the camera follow it).
signal floor_rebuilt(floor_index: int)
## Addition: the screen reached void (fade_to_void returns this signal).
signal void_reached

## Proposed: Pixels per cell: DCSS tiles drawn at 1:1 (DECISIONS T3).
const CELL_SIZE := 32

## Proposed: The "no cell" value of mouse_cell and of the overlays (the same as RunQueries.NO_CELL).
const NO_CELL := Vector2i(-1, -1)
## Addition (milestone 20 step 4): [method fly_target]'s "no target" (no HUD lends one).
const NO_TARGET := Vector2(-1.0, -1.0)
## Addition (UI_DESIGN 32.5): a mote rises over each visible stairs every this many seconds (ambient).
const STAIRS_MOTE_EVERY := 0.5
## Addition: an ember rises over each visible wall torch every this many seconds (ambient).
const TORCH_EMBER_EVERY := 0.7
## Addition (milestone 20 step 5; UI_DESIGN 32.7): a cast's flash reaches this many cells past its area's farthest
## cell (and at least this far round its centre).
const CAST_LIGHT_REACH := 1.5
## Addition: the map's edge shade (UI_DESIGN 32.7 "vignette": 12 % at the edges) at the Full light; half at Soft.
const EDGE_SHADE_FULL := 0.12
const EDGE_SHADE_SOFT := 0.06

const _VIEW_SCENE := preload("res://scenes/world/entity_view.tscn")
const _WIPE_SHADER := preload("res://scripts/view/fx/screen_wipe.gdshader")
## Addition (DECISIONS BL4): a boss's light reaches this many times a champion's (milestone 22's halo scale).
const BOSS_LIGHT_SCALE := 2
## Addition (2026-11-14, DECISIONS UL19): a champion's ki aura, this share of a boss's.
const CHAMPION_KI_RATE := 0.35
## Addition (2026-11-14, DECISIONS UL18): a good drop's ki aura, this share of a boss's by its tier (LootAura.TIER_*:
## none, Uncommon, Rare, Epic, Legendary).
const LOOT_KI_RATES: Array[float] = [0.0, 0.35, 0.5, 0.65, 0.8]

var _run: RunSession = null
var _floor: DungeonFloor = null
# Milestone 22 step 3: the boss floor's storm (BossStorm).
var _storm: BossStorm = null
# Roadmap milestone 24 (DECISIONS TB4): a boss floor's backdrop (the Unspeakable's and Ereshkigal's).
var _backdrop: BossBackdrop = null
var _views: Array[EntityView] = []
var _by_id: Dictionary = {}
var _hero_view: EntityView = null
var _hero_equipment: Equipment = null
var _timings: VisualTimings = null
var _curtain_tween: Tween = null
var _held: bool = false
# Milestone 20 step 4: where the HUD's flight targets come from (Hud.fly_target), the visible torches' cells of the
# floor, and the ambient bursts' clocks.
var _fly_targets: Callable = Callable()
var _torches: Array[Vector2i] = []
var _stairs_clock: float = 0.0
var _torch_clock: float = 0.0
# Milestone 20 step 5: the casts' light flashes ({light, duration, left}), the fog masks' version the light holds, the
# curtain's wipe material.
var _casts: Array[Dictionary] = []
var _light_version: int = -1
var _wipe: ShaderMaterial = null
# The glinting piles: {entity id: glint period}.
var _glints: Dictionary = {}
# Milestone 21 step 4: the Blood setting (Settings.BLOOD_*).
var _blood_level: int = Settings.BLOOD_FULL

@onready var _terrain: TerrainView = %Terrain
@onready var _blood: BloodView = %Blood
@onready var _entities: Node2D = %Entities
@onready var _fog: FogView = %Fog
@onready var _tint: CanvasModulate = %BiomeTint
@onready var _camera: CameraRig = %Camera
@onready var _overlays: CellOverlays = %CellOverlays
@onready var _bars: EntityBars = %EntityBars
@onready var _marks: PartyMarks = %PartyMarks
@onready var _fx: FxLayer = %Fx
@onready var _curtain: ColorRect = %Curtain
@onready var _screen_fx: ScreenFx = %ScreenFx
@onready var _bursts: PixelBurst = %Bursts
@onready var _light: WorldLight = %Light
@onready var _aura: LootAura = %LootAura
@onready var _loot_bursts: PixelBurst = %LootBursts
@onready var _blood_bursts: PixelBurst = %BloodBursts
@onready var _aura_bursts: PixelBurst = %AuraBursts
# DECISIONS BL4: the bosses' aura's clocks.
var _boss_ki: BossKi = BossKi.new()


func _ready() -> void:
	_aura.set_bursts(_loot_bursts)
	_blood_bursts.set_landing(_on_droplet_landed)
	_timings = _fx.timings()
	_screen_fx.set_timings(_timings)
	_bars.bind(self)
	_marks.bind(self)
	_fx.timings_changed.connect(set_timings)
	_curtain.color = UiPalette.VOID
	_curtain.modulate.a = 0.0
	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Milestone 20 step 5 (DECISIONS JU13): the curtain's alpha is the wipe's amount.
	_wipe = ShaderMaterial.new()
	_wipe.shader = _WIPE_SHADER
	_curtain.material = _wipe
	_apply_settings()
	if not Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.connect(_on_setting_changed)
	# Milestone 22 step 3 (the user's change to DECISIONS LV15): a boss floor's storm, over the entities.
	_storm = BossStorm.new()
	_storm.name = "BossStorm"
	add_child(_storm)
	_storm.bind(self)
	# Roadmap milestone 24 (DECISIONS TB4; UI_DESIGN 36.2): a boss floor's backdrop, behind and faintly over the map.
	_backdrop = BossBackdrop.new()
	_backdrop.name = "BossBackdrop"
	add_child(_backdrop)
	_backdrop.bind(self)


func _exit_tree() -> void:
	_unfollow_equipment()
	if Settings.changed.is_connected(_on_setting_changed):
		Settings.changed.disconnect(_on_setting_changed)
	# Milestone 21 step 1: a world leaving in a hold never leaves the world springs held for the next one.
	if _held:
		UiSpring.world_held = false
	UiSpring.world_rate = 1.0


## Proposed: Keeps the run whose floor and entities the views read their looks from (templates, the hero's body and
## equipment, piles). DungeonScene calls it after RunSession.start(), before the opening batch plays.
func bind(run: RunSession) -> void:
	if _run != null and _run.sneak_changed.is_connected(_on_sneak_changed):
		_run.sneak_changed.disconnect(_on_sneak_changed)
	_run = run
	if _run != null:
		_run.sneak_changed.connect(_on_sneak_changed)


# UI_DESIGN 22.2: the party's sprites fade while it sneaks (EntityView.set_sneaking), at once: the toggle is free.
func _on_sneak_changed(on: bool) -> void:
	for view: EntityView in _views:
		view.set_sneaking(on)


## Addition: the run bound (null before bind).
func bound_run() -> RunSession:
	return _run


## Builds the terrain and the fog of [param dfloor], frees every entity view, sets the camera's map bounds and the biome
## tint, then emits floor_rebuilt. The replay calls it at run start and behind the fade of a floor change; the views of
## the floor come from its SPAWN events, never from here.
func rebuild(dfloor: DungeonFloor) -> void:
	_floor = dfloor
	_clear_views()
	_terrain.build(dfloor)
	_blood.clear()
	_fog.build(dfloor)
	_overlays.clear_all()
	_overlays.set_floor(dfloor)
	_fx.clear()
	_bursts.clear()
	_loot_bursts.clear()
	_blood_bursts.clear()
	_aura_bursts.clear()
	_boss_ki.reset()
	_torches = _terrain.torch_cells()
	_casts.clear()
	_light.set_map(Vector2i(dfloor.width, dfloor.height) if dfloor != null else Vector2i.ZERO)
	_light_version = -1
	_camera.set_map_size(map_rect().size)
	apply_biome_tint()
	_bars.refresh()
	floor_rebuilt.emit(dfloor.index if dfloor != null else -1)


## Addition (DECISIONS CH11; ARCHITECTURE §33.7): redraws the terrain of [param dfloor] after a champion room was
## carved (its door opened). The entity views, the fog (the round's view reveals the room), the overlays and the
## camera stay as they are.
func redraw_terrain(dfloor: DungeonFloor) -> void:
	if dfloor == null:
		return
	_floor = dfloor
	_terrain.build(dfloor)
	_torches = _terrain.torch_cells()


## Sets the World layer's CanvasModulate to the floor's default biome ambient_tint (DECISIONS G31); the overlays keep
## their colours.
func apply_biome_tint() -> void:
	var tint := Color.WHITE
	if _floor != null and not _floor.biomes.is_empty() and _floor.biomes[0] != null:
		tint = _floor.biomes[0].ambient_tint
	_tint.color = tint
	_fog.set_tint_compensation(tint)


## The world position of [param c]'s centre.
func cell_to_world(c: Vector2i) -> Vector2:
	return cell_center(c)


## The cell containing the world position [param p].
func world_to_cell(p: Vector2) -> Vector2i:
	return cell_of(p)


## Addition: the world position of [param c]'s centre (static: EntityView and tests use it).
static func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * CELL_SIZE + CELL_SIZE / 2.0, c.y * CELL_SIZE + CELL_SIZE / 2.0)


## Addition: the cell containing world position [param p] (static).
static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL_SIZE), floori(p.y / CELL_SIZE))


## The cell under the pointer, or NO_CELL off the floor.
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
## 0 when the screen shows the cell free. PlayerInput records commands from it, as the player meant them (UI_DESIGN
## 6.8). Only what the screen shows counts: views the fog hides or a fade removed, corpses and piles are not occupants.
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


## Proposed: Creates the view of [param entity] at [param at_cell] (an instance of scenes/world/entity_view.tscn), or
## returns the existing one. The replay calls it on SPAWN. The hero's view becomes the camera's target (with a snap)
## and its paperdoll follows Equipment.changed (no event marks an equipment change: items status).
func spawn_view(entity: Entity, at_cell: Vector2i) -> EntityView:
	if entity == null:
		return null
	var existing := view_of(entity.id)
	if existing != null:
		return existing
	var view := _VIEW_SCENE.instantiate() as EntityView
	view.timings = _timings
	view.name = "Entity%d" % entity.id
	_entities.add_child(view)
	view.setup(entity, at_cell, cell_to_world(at_cell))
	var look := biome_look(entity, _floor)
	if look != null:
		view.set_base_look(look)
	# Roadmap milestones 23 and 24 (DECISIONS TM1, TB1): a tall boss draws its two halves.
	view.set_tall_look(TallLook.of(entity))
	view.set_sneaking(_run != null and _run.is_sneaking())
	view.display_changed.connect(_bars.refresh)
	_views.append(view)
	_by_id[entity.id] = view
	if view.is_hero:
		_hero_view = view
		_follow_equipment(entity)
		_camera.follow(view)
	# Milestone 20 step 5: a Rare-or-better pile glints.
	var glint_period := UiMotion.glint_period(pile_rarity(entity.id))
	if glint_period > 0.0:
		_glints[entity.id] = glint_period
	# Milestone 21 step 3: an Uncommon-or-better pile glows.
	_track_aura(entity.id)
	_bars.refresh()
	return view


## Addition (DECISIONS CU30; ARCHITECTURE §35.6): the drawing [param entity] wears on [param dfloor] in place of its
## template's: the stairs down and the exit door take the floor's default biome's stairs and exit drawings; null for
## anything else, or when the biome has none.
static func biome_look(entity: Entity, dfloor: DungeonFloor) -> Texture2D:
	if entity == null or dfloor == null or dfloor.biomes.is_empty() or dfloor.biomes[0] == null:
		return null
	match entity.interact:
		Enums.InteractKind.STAIRS_DOWN:
			return dfloor.biomes[0].stairs_texture
		Enums.InteractKind.EXIT:
			return dfloor.biomes[0].exit_texture
	return null


## Addition (DECISIONS CU32): blood where the living thing of [param id] died (its DEATH left a corpse): BloodView on the
## cell of its view, green for the families that bleed green. Presentation only; the decals go with the floor.
## Addition (milestone 21 step 4; DECISIONS MJ5; UI_DESIGN 33.5), by the Blood setting:
## - [param body] (VisualFacts) names its matter (empty: by its kind, CU32's rule); [param direction] is its killing
##   blow; [param seconds] the pool's spread (0: at once); [param gush] throws the gush along the blow.
## - Full: a pool on its cell (a wide red puddle, BloodView.POOLS, with its splash beside a wall; or green), spreading;
##   a champion ([code]big[/code])
##   a second one on the next walkable cell along the blow (else on its own cell); a soft body's green ichor (it
##   vanishes); the gush of 12-18 droplets (Particles allowing). The undead and constructs leave nothing.
## - Light: milestone 20's: one splatter a corpse, at once, a cell keeping its first blood. Off: nothing.
func add_blood(id: int, body: StringName = &"", direction: Vector2 = Vector2.ZERO, seconds: float = 0.0,
		gush: bool = false) -> void:
	var view := view_of(id)
	if view == null or _floor == null or _blood_level == Settings.BLOOD_OFF:
		return
	var matter := BloodView.matter_of(body)
	if body == &"":
		var entity := _run.registry.find_any(id) if _run != null and _run.registry != null else null
		matter = BloodView.MATTER_GREEN if BloodView.bleeds_green(entity.kind if entity != null else null) \
				else BloodView.MATTER_RED
	var cell := view.cell
	if _blood_level == Settings.BLOOD_LIGHT:
		# Milestone 20's blood: a corpse's splatter, at once, a cell keeping its first blood.
		if (matter == BloodView.MATTER_RED or matter == BloodView.MATTER_GREEN) and _blood.splat_count(cell) == 0:
			_blood.add(cell, _floor, matter == BloodView.MATTER_GREEN)
		return
	if matter != BloodView.MATTER_RED and matter != BloodView.MATTER_GREEN and matter != BloodView.MATTER_ICHOR:
		return
	var green := matter != BloodView.MATTER_RED
	_blood.add(cell, _floor, green, seconds, true)
	if body == VisualFacts.BODY_BIG:
		_blood.add(BloodView.behind(cell, direction, _floor), _floor, green, seconds, true)
	if gush and seconds > 0.0 and matter != BloodView.MATTER_ICHOR:
		var burst_id: StringName = ReplayBursts.GUSHES[ReplayBursts.BLOOD_GREEN if green else ReplayBursts.BLOOD]
		_blood_bursts.emit(burst_id, cell_to_world(cell), direction)


## Addition (milestone 21 step 4; DECISIONS MJ5; UI_DESIGN 33.5): a hit's matter on the view of [param id] (the replay
## calls it only where the player sees the victim), by the Blood setting:
## - Full: its body's ([param body]) burst on %BloodBursts along [param direction] (a tick's all round), its count scaled
##   by [param share] of the victim's max HP the hit took ([param crit], [param tick]: ReplayBursts.droplet_amount) and
##   its speed (droplet_speed); every droplet that lands leaves a dot. A heavy blow (ReplayBursts.is_heavy, not a tick)
##   of red or green blood splatters the floor behind the victim and a red one paints the wall it points at.
## - Light: milestone 20's burst on %Bursts (a crit ×1.5, a tick ×0.5), lying at the feet, leaving nothing.
## - Off: no blood; the bone chips and globs stay as Light's particles, leaving nothing.
## [param droplets] false (the Instant speed, a skip): no particles, the decals at once.
func bleed(id: int, body: StringName, direction: Vector2, share: float, crit: bool, tick: bool,
		droplets: bool) -> void:
	var view := view_of(id)
	if view == null or _floor == null:
		return
	var matter := BloodView.matter_of(body)
	var burst_id: StringName = ReplayBursts.HITS.get(body, ReplayBursts.BLOOD)
	if matter == BloodView.MATTER_NONE or not ReplayBursts.is_matter(burst_id):
		return
	var at := cell_to_world(view.cell)
	var bloody := matter == BloodView.MATTER_RED or matter == BloodView.MATTER_GREEN
	if _blood_level != Settings.BLOOD_FULL:
		if droplets and (_blood_level == Settings.BLOOD_LIGHT or not bloody):
			var legacy := ReplayBursts.CRIT_AMOUNT if crit else 1.0
			if tick:
				legacy = ReplayBursts.TICK_AMOUNT
			_bursts.emit(ReplayBursts.LIGHT_BURSTS[burst_id], at, direction, Color.WHITE, legacy)
		return
	if droplets:
		_blood_bursts.emit(burst_id, at, direction, Color.WHITE, ReplayBursts.droplet_amount(share, crit, tick),
				ReplayBursts.droplet_speed(share))
	if bloody and not tick and direction != Vector2.ZERO and ReplayBursts.is_heavy(share, crit):
		_blood.add_hit(view.cell, direction, _floor, matter == BloodView.MATTER_GREEN)


## Addition (milestone 21 step 4): the burst the Blood setting lets [param burst_id] be: at Off a vanishing death's red
## or green chunks (ReplayBursts.BLEEDING_DEATHS) fall as dust; anything else as it is.
func burst_for(burst_id: StringName) -> StringName:
	if _blood_level == Settings.BLOOD_OFF and ReplayBursts.BLEEDING_DEATHS.has(burst_id):
		return ReplayBursts.DUST
	return burst_id


## Addition (milestone 21 step 4): the Blood setting in use (Settings.BLOOD_*).
func blood_level() -> int:
	return _blood_level


## Addition (milestone 21 step 4): the particles of blood at Full (the droplets, chips, globs and gushes that land and
## stay): after the entity views, under the light and the fog.
func blood_bursts() -> PixelBurst:
	return _blood_bursts


## Addition (milestone 21 step 4; tests): a droplet of %BloodBursts landed on the whole pixel [param at]: a dot of
## %Blood, unless it fell over a wall or on a cell never explored (where the fog has always hidden it).
func droplet_landed(at: Vector2, size: int, color: Color) -> void:
	if _floor == null:
		return
	var cell := cell_of(at)
	if not _floor.is_walkable(cell) or not _floor.is_explored(cell):
		return
	_blood.add_dot(at, size, color)


func _on_droplet_landed(at: Vector2, size: int, color: Color) -> void:
	droplet_landed(at, size, color)


## Addition (DECISIONS CU32, tests): the floor's blood layer.
func blood() -> BloodView:
	return _blood


## Proposed: Frees the view of [param id] (DESPAWN, a vanishing DEATH). It leaves the tree at once.
func free_view(id: int) -> void:
	var view: EntityView = _by_id.get(id)
	_by_id.erase(id)
	_glints.erase(id)
	_aura.remove(id)
	if view == null:
		return
	_views.erase(view)
	if view == _hero_view:
		_hero_view = null
		_unfollow_equipment()
	if is_instance_valid(view):
		if view.get_parent() != null:
			view.get_parent().remove_child(view)
		view.queue_free()
	_bars.refresh()


## Proposed: Every live view, in creation order (a copy).
func views() -> Array[EntityView]:
	return _views.duplicate()


## Addition: the live views without a copy, for the drawers of the world view (EntityBars): never modify it.
func view_array() -> Array[EntityView]:
	return _views


## Proposed: The player's view (the camera target), or null before its SPAWN.
func hero_view() -> EntityView:
	return _hero_view if _hero_view != null and is_instance_valid(_hero_view) else null


## Proposed: The terrain layer.
func terrain() -> TerrainView:
	return _terrain


## Proposed: The fog of war (the replay cross-fades it).
func fog() -> FogView:
	return _fog


## Proposed: The cell overlays on the World-overlays layer: targeting, travel paths, hover cursors, threat cells (what
## M15 decides to show).
func overlays() -> CellOverlays:
	return _overlays


## Proposed: The floating texts, projectiles and blast bursts (driven by the replay).
func fx() -> FxLayer:
	return _fx


## Proposed: The enemy HP bars and status badges.
func bars() -> EntityBars:
	return _bars


## Proposed: The camera rig (the free rect comes from WindowManager.free_rect_changed, wired by DungeonScene).
func camera() -> CameraRig:
	return _camera


## Addition (DECISIONS JU9; ARCHITECTURE §39.4): the screen effects over the map: the hero's damage band and the
## low-health vignette (the HUD's heartbeat drives the vignette).
func screen_fx() -> ScreenFx:
	return _screen_fx


## Addition (DECISIONS JU7; ARCHITECTURE §39.4): the hit-stop holds the picture: while [param on], the entity views
## (walks, lunges, recoils, flashes, fades) and the missiles in flight do not advance; the camera's shake, the floating
## texts, the fog and the screen effects go on. The replay holds and releases it with its clock.
func set_held(on: bool) -> void:
	if on == _held:
		return
	_held = on
	_entities.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_fx.set_held(on)
	# Milestone 20 step 4: the world's particles hold with the views (the flights to the HUD fly on).
	_bursts.set_held(on)
	_loot_bursts.set_held(on)
	# Milestone 21 step 4: the flying droplets too (the pools' spread waits in _process).
	_blood_bursts.set_held(on)
	# DECISIONS BL4: and the bosses' aura.
	_aura_bursts.set_held(on)
	# Milestone 21 step 1 (DECISIONS MJ6): and so do the world springs (the recoil, the numbers, the bars, a pile).
	UiSpring.world_held = on


## Addition: whether the hit-stop holds the picture now.
func is_held() -> bool:
	return _held


## Addition (milestone 20 step 4; DECISIONS JU10): the particles (the replay's bursts, the flights to the HUD, the
## ambient motes).
func bursts() -> PixelBurst:
	return _bursts


## Addition (DECISIONS JU11; ARCHITECTURE §39.5): the HUD lends its flight targets: [param source] is
## [code]func(kind: StringName) -> Vector2[/code] (Hud.fly_target), the canvas point a flight of [param kind] lands
## on, [constant NO_TARGET] for none. An empty Callable takes them back.
func set_fly_targets(source: Callable) -> void:
	_fly_targets = source


## Addition: the canvas point a flight of [param kind] (&"gold", &"bag", &"xp") lands on, from the HUD's
## [method set_fly_targets]; [constant NO_TARGET] without a HUD (then nothing flies).
func fly_target(kind: StringName) -> Vector2:
	if not _fly_targets.is_valid():
		return NO_TARGET
	var point: Variant = _fly_targets.call(kind)
	return point if point is Vector2 else NO_TARGET


## Addition (milestone 20 step 5; DECISIONS JU12; ARCHITECTURE §39.6): the dungeon's light pass.
func light() -> WorldLight:
	return _light


## Addition (DECISIONS JU12; UI_DESIGN 32.7): a fire, lightning or holy cast lights its area: a flash of the
## [param element]'s light (WorldLight.CAST_COLORS; other elements light nothing) round [param cell] reaching
## [param radius_cells] cells, fading out over [param duration] seconds (QUAD in: it holds, then goes). The replay
## calls it at the cast and at the area's impact; never with Reduce flashing (a flash), at the Instant speed or in a
## skip. Returns whether a flash was added.
func flash_light(cell: Vector2i, element: StringName, radius_cells: float, duration: float) -> bool:
	if not WorldLight.CAST_COLORS.has(element) or duration <= 0.0 or EntityView.reduce_flashing:
		return false
	var at := cell_center(cell)
	# An area's impact and its victims' hits land together: a flash already lighting this point of the same element,
	# just started, is the same light (the area's flash is not doubled per victim).
	for cast: Dictionary in _casts:
		var lit: Dictionary = cast["light"]
		if lit["color"] == WorldLight.CAST_COLORS[element] and float(cast["duration"]) - float(cast["left"]) < 0.05 \
				and (Vector2(lit["pos"]) - at).length() < float(lit["radius"]):
			return false
	var glow := WorldLight.make_light(WorldLight.KIND_CAST, at, maxf(radius_cells, 1.0) * CELL_SIZE,
			WorldLight.CAST_COLORS[element], WorldLight.CAST_POWER, WorldLight.CAST_FALLOFF)
	_casts.append({"light": glow, "duration": duration, "left": duration})
	return true


## Addition: every light source of this frame before the cap (DECISIONS JU12): the hero's light; each wall torch on a
## cell the fog shows in view, flickering; the glow of each stairs shown in view and of each living champion shown,
## breathing; the casts' flashes still lighting; since milestone 21 step 3, the loot lights of the Rare-or-better piles
## in view (LootAura.light_sources: at most 4, the nearest to the hero). WorldLight.nearest keeps 16 of them.
func light_sources() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null:
		return out
	var hero := hero_view()
	if hero != null:
		out.append(WorldLight.make_light(WorldLight.KIND_HERO, hero.position, WorldLight.HERO_RADIUS,
				WorldLight.HERO_COLOR, WorldLight.HERO_POWER, WorldLight.HERO_FALLOFF))
	for c: Vector2i in _torches:
		if _fog.is_shown_visible(c):
			out.append(WorldLight.make_light(WorldLight.KIND_TORCH, cell_center(c), WorldLight.TORCH_RADIUS,
					WorldLight.TORCH_COLOR, WorldLight.TORCH_POWER * _light.flicker(c), WorldLight.TORCH_FALLOFF))
	var breath := _light.breath()
	for view: EntityView in _views:
		if view.fog_hidden or not view.visible:
			continue
		if view.interact == Enums.InteractKind.STAIRS_DOWN and _fog.is_shown_visible(view.cell):
			out.append(WorldLight.make_light(WorldLight.KIND_STAIRS, view.position, WorldLight.STAIRS_RADIUS,
					WorldLight.STAIRS_COLOR, WorldLight.STAIRS_POWER * breath, WorldLight.GLOW_FALLOFF))
		elif view.is_champion and view.alive:
			out.append(WorldLight.make_light(WorldLight.KIND_CHAMPION, view.position, WorldLight.CHAMPION_RADIUS,
					WorldLight.CHAMPION_COLOR, WorldLight.CHAMPION_POWER * breath, WorldLight.GLOW_FALLOFF))
		elif view.is_boss and view.alive:
			# Milestone 22 step 3 (DECISIONS LV15): a boss's aura glows twice as far as a champion's; since 2026-11-14
			# (BL4) in its theme's colour.
			out.append(WorldLight.make_light(WorldLight.KIND_CHAMPION, view.position,
					WorldLight.CHAMPION_RADIUS * BOSS_LIGHT_SCALE, view.boss_aura_color,
					WorldLight.CHAMPION_POWER * breath, WorldLight.GLOW_FALLOFF))
	for cast: Dictionary in _casts:
		var glow: Dictionary = (cast["light"] as Dictionary).duplicate()
		var spent := 1.0 - float(cast["left"]) / maxf(float(cast["duration"]), 0.001)
		glow["intensity"] = WorldLight.CAST_POWER * (1.0 - spent * spent)
		out.append(glow)
	out.append_array(_aura.light_sources(light_centre()))
	return out


## Addition: the floor's wall torches (TerrainView.torch_cells, taken at each build and redraw).
func torch_cells() -> Array[Vector2i]:
	return _torches.duplicate()


## Addition (tests and tools): replaces the floor's wall torches with [param cells] until the next build or redraw.
func set_torch_cells(cells: Array[Vector2i]) -> void:
	_torches = cells.duplicate()


## Addition: where the nearest lights are counted from: the hero's view, else the middle of the screen.
func light_centre() -> Vector2:
	var hero := hero_view()
	if hero != null:
		return hero.position
	if not is_inside_tree():
		return map_rect().get_center()
	return get_viewport().get_canvas_transform().affine_inverse() * (get_viewport().get_visible_rect().size / 2.0)


func _process(delta: float) -> void:
	_ambient(delta)
	update_boss_aura(delta)
	update_aura(delta)
	update_light(delta)
	_sweep_glints()
	# Milestone 21 step 4: the corpses' pools spread on the world's clock; the hit-stop holds them.
	if not _held:
		_blood.advance(delta)


## Addition (milestone 20 step 5): feeds the light pass, [param delta] seconds on (its _process; tests step it): the
## fog's masks when they changed (else only its cross-fade's progress) and this frame's nearest lights; the casts'
## flashes run out on the engine clock (like the blasts, the hit-stop does not hold them).
func update_light(delta: float) -> void:
	for i in range(_casts.size() - 1, -1, -1):
		_casts[i]["left"] = float(_casts[i]["left"]) - delta
		if float(_casts[i]["left"]) <= 0.0:
			_casts.remove_at(i)
	if _floor == null or not _light.is_lighting():
		return
	var version := _fog.shown_version()
	if version != _light_version:
		_light_version = version
		var masks := _fog.shown_masks()
		_light.set_shown(masks[0], masks[1], _fog.shown_progress())
	else:
		_light.set_progress(_fog.shown_progress())
	_light.set_lights(WorldLight.nearest(light_sources(), light_centre()))


# UI_DESIGN 32.5's ambient bursts at the Full setting: a mote over each visible stairs every 0.5 s, an ember over each
# visible wall torch every 0.7 s. Only what the player sees now (the fog is the authority). Milestone 21 step 3: the
# rare piles' motes are the loot aura's (LootAura, under the entities), no longer a loot_glint here.
func _ambient(delta: float) -> void:
	if _floor == null or _bursts.amount_level() < PixelBurst.AMOUNT_FULL:
		return
	_stairs_clock += delta
	_torch_clock += delta
	if _stairs_clock >= STAIRS_MOTE_EVERY:
		_stairs_clock = fmod(_stairs_clock, STAIRS_MOTE_EVERY)
		for view: EntityView in _views:
			if view.interact == Enums.InteractKind.STAIRS_DOWN and _sees(view):
				_bursts.emit(ReplayBursts.STAIRS_MOTES, cell_to_world(view.cell))
	if _torch_clock >= TORCH_EMBER_EVERY:
		_torch_clock = fmod(_torch_clock, TORCH_EMBER_EVERY)
		for c: Vector2i in _torches:
			if _floor.is_visible(c):
				_bursts.emit(ReplayBursts.TORCH_EMBERS, cell_to_world(c))


## Addition (DECISIONS BL4): the bosses whose aura rises now (BossKi.emitter each): every living boss the player
## sees, at its view's position, in its aura's colour, round its drawing's outline (EntityView.aura_points).
func boss_emitters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null:
		return out
	for view: EntityView in _views:
		if view.is_boss and view.boss_aura_shown() and _sees(view):
			out.append(BossKi.emitter(view.position, view.boss_aura_color, view.aura_points()))
	return out


## Addition (DECISIONS BL4): steps the bosses' ki-like aura [param delta] seconds on (its _process; tests step it):
## BossKi throws the flames and sparks of [method boss_emitters] on %AuraBursts. Returns the particles thrown.
func update_boss_aura(delta: float) -> int:
	var emitters := boss_emitters()
	emitters.append_array(champion_emitters())
	emitters.append_array(loot_emitters())
	return _boss_ki.advance(delta, _aura_bursts, emitters)


## Addition (2026-11-14, DECISIONS UL19, the user's word: "they should have a bit of an aura as well, similar to the
## floor bosses but less"): every living champion the player sees throws a lesser ki aura in the champion's warm gold
## (WorldLight.CHAMPION_COLOR), [constant CHAMPION_KI_RATE] of a boss's, round its drawing; its halo stays.
func champion_emitters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _floor == null:
		return out
	for view: EntityView in _views:
		if view.is_champion and not view.is_boss and view.alive and _sees(view):
			out.append(BossKi.emitter(view.position, WorldLight.CHAMPION_COLOR, view.aura_points(), CHAMPION_KI_RATE))
	return out


## Addition (2026-11-14, DECISIONS UL18, the user's word: "something almost like the aura on a floor boss, but using
## the color of the item's respective rarity, unless it is common"): every pile of Uncommon or better in view throws a
## calm ki aura round its drawing in its best item's rarity colour, a share of a boss's by its tier
## ([constant LOOT_KI_RATES]); Common and gold none. A remembered pile throws nothing.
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
		out.append(BossKi.emitter(view.position, _run.game.rarity.color_for(pile_rarity(view.entity_id)),
				view.aura_points(), LOOT_KI_RATES[tier]))
	return out


## Addition (DECISIONS BL4; tests and captures): seeds the bosses' aura, its particles and its outline points' picks.
func set_aura_seed(value: int) -> void:
	_aura_bursts.set_seed(value)
	_boss_ki.set_seed(value)


## Addition (DECISIONS BL4; tests): the particles of the bosses' aura (under the entity views).
func aura_bursts() -> PixelBurst:
	return _aura_bursts


# Whether the player sees [param view] now: shown, alive and on a visible cell.
func _sees(view: EntityView) -> bool:
	return view.alive and not view.fog_hidden and _floor.is_visible(view.cell)


## Addition (UI_DESIGN 32.5 "loot_glint"): the rarity colour of the best item on the pile of entity [param id] when it
## is Rare or better, else a transparent colour (no glint).
func rare_pile_color(id: int) -> Color:
	var none := Color(0.0, 0.0, 0.0, 0.0)
	if _run == null or _run.registry == null:
		return none
	var best := pile_rarity(id)
	if best < Enums.Rarity.RARE or _run.game == null or _run.game.rarity == null:
		return none
	return _run.game.rarity.color_for(best)


## Addition (milestone 20 step 5): the rarity (Enums.Rarity) of the best item, gold aside, on the pile of entity
## [param id]; -1 for none (not a pile, gold only, no run).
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


## Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7): the glint's period of each Rare-or-better pile
## shown ({entity id: seconds}), as of the last spawn or reconciliation.
func pile_glints() -> Dictionary:
	return _glints.duplicate()


# Which piles glint (rebuilt when views spawn and at each reconciliation: a pickup changes a pile). Milestone 21 step 3:
# and which glow, by their rarity now.
func _refresh_glints() -> void:
	_glints.clear()
	for view: EntityView in _views:
		var period := UiMotion.glint_period(pile_rarity(view.entity_id))
		if period > 0.0:
			_glints[view.entity_id] = period
		else:
			view.set_glint(-1.0)
		_track_aura(view.entity_id)


## Addition (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4): the loot aura drawn under the entities.
func loot_aura() -> LootAura:
	return _aura


## Addition (milestone 21 step 3): the particles under the entities (the aura's motes and the flare's ring).
func loot_bursts() -> PixelBurst:
	return _loot_bursts


## Addition (milestone 21 step 3; DECISIONS MJ4; UI_DESIGN 33.4): the flare of the pile [param id] as it first comes
## into view (the replay decides when: once per pile per floor, never a pile the party dropped, never at the Instant
## speed or in a skip): its glow grows from nothing with a bounce, a ring of motes bursts out and a Legendary's beam
## shoots up. Returns false when the pile has no Rare-or-better aura or the fog does not show its cell in view.
func flare_loot(id: int) -> bool:
	var view := view_of(id)
	if view == null or _floor == null:
		return false
	_track_aura(id)
	if not _fog.is_shown_visible(view.cell):
		return false
	return _aura.flare(id)


## Addition (milestone 21 step 3): feeds the loot aura, [param delta] seconds on (its _process; tests step it): the
## fog's state of each glowing pile (in view, remembered, or hidden: unexplored, never seen, or going away), Reduce
## flashing (or the screenshot tool's UiMotion.motion_held) holding its breath still, then its clocks.
func update_aura(delta: float) -> void:
	_aura.set_still(EntityView.reduce_flashing or UiMotion.motion_held)
	for id: int in _aura.ids():
		_aura.set_state(id, _aura_state(view_of(id)))
	_aura.advance(delta)


# Shows, updates or removes the aura of the pile [param id] by its best item now (Uncommon or better glows).
func _track_aura(id: int) -> void:
	var view := view_of(id)
	var rarity := pile_rarity(id)
	if view == null or LootAura.tier_of(rarity) == LootAura.TIER_NONE or _run == null or _run.game == null \
			or _run.game.rarity == null:
		_aura.remove(id)
		return
	_aura.put(id, view.cell, rarity, _run.game.rarity.color_for(rarity))


# How the fog shows the pile of [param view] (LootAura.STATE_*): hidden while its view is (never seen, out of view
# and not remembered, fading away) or its cell unexplored; in view on a cell the fog shows in view; else remembered.
func _aura_state(view: EntityView) -> int:
	if view == null or _floor == null or not view.visible or view.fog_hidden or view.target_alpha() <= 0.0 \
			or not _fog.is_shown_explored(view.cell):
		return LootAura.STATE_HIDDEN
	return LootAura.STATE_IN_VIEW if _fog.is_shown_visible(view.cell) else LootAura.STATE_REMEMBERED


# Sweeps the glint of each Rare-or-better pile the player sees (held still by Reduce flashing and the screenshot tool).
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


## Addition: the floor shown (null before the first rebuild).
func current_floor() -> DungeonFloor:
	return _floor


## Addition (milestone 22 step 3): the boss floor's storm (tests, captures).
func storm() -> BossStorm:
	return _storm


## Addition (roadmap milestone 24): the boss floor's backdrop (tests, captures).
func backdrop() -> BossBackdrop:
	return _backdrop


## Addition: the durations the views, the effects and the camera use (FxLayer.set_timings passes them on here too).
func set_timings(visual_timings: VisualTimings) -> void:
	if visual_timings == null:
		return
	_timings = visual_timings
	_fx.set_timings(visual_timings)
	_camera.set_timings(visual_timings)
	_screen_fx.set_timings(visual_timings)
	for view: EntityView in _views:
		view.timings = visual_timings


## Addition: the durations in use.
func timings() -> VisualTimings:
	return _timings


## Proposed: The floor's extent in world pixels.
func map_rect() -> Rect2:
	if _floor == null:
		return Rect2()
	return Rect2(0.0, 0.0, _floor.width * CELL_SIZE, _floor.height * CELL_SIZE)


## Proposed: [param cell]'s rect in canvas coordinates: the anchor of world tooltips, the target card and the edge
## arrows.
func cell_canvas_rect(cell: Vector2i) -> Rect2:
	var world_rect := Rect2(cell.x * CELL_SIZE, cell.y * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	if not is_inside_tree():
		return world_rect
	var canvas_rect := get_viewport().get_canvas_transform() * world_rect
	return Rect2(canvas_rect.position.round(), canvas_rect.size.round())


## Proposed: Fades the world and its overlays to void over [param duration] (the floor-change curtain, UI_DESIGN 8.2);
## the returned signal fires once the screen is void, on a later frame (never inside this call). A [param duration] of
## 0 or less makes the void opaque at once, as fade_from_void(0) hides it at once: the replay rebuilds the floor right
## after asking for it, behind a whole void (its signal still comes on a later frame).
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


## Proposed: Fades the world back in over [param duration].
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


## Addition: how opaque the void curtain is (0 = the world shows). Milestone 20 step 5: it is the wipe's amount, the
## share of the screen's pixels the void covers.
func void_amount() -> float:
	return _curtain.modulate.a if _curtain.visible else 0.0


## Addition (milestone 20 step 5; UI_DESIGN 32.6): the curtain's wipe (tests read its parameters).
func curtain_wipe() -> ShaderMaterial:
	return _wipe


# The wipe grows out of the hero's cell (a fade out) or opens from it ([param reveal], a fade in); from the middle of
# the screen without a hero.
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


## Proposed: Snaps every view to the simulation: cell, HP, conditions, look and fog visibility (UI_DESIGN 8.1 step 6).
## The replay calls it after a batch's last beat; it is invisible when the tweens finished, a safety net otherwise: a
## view whose walk or fade is still heading to the right place is left alone, a view whose entity was removed without
## its DESPAWN is freed (with a warning). The fog takes the floor's field of view and the grid its explored cells.
func reconcile() -> void:
	if _run == null:
		return
	if _floor != null and not _fog.is_fading():
		_fog.fade_to_current(0.0)
	for view: EntityView in _views.duplicate():
		var entity := _run.registry.find_any(view.entity_id) if _run.registry != null else null
		if entity == null:
			continue
		if entity.life == Enums.LifeState.REMOVED:
			if entity != _run.player:
				push_warning("DungeonView.reconcile: entity %d was removed without its DESPAWN; its view is freed."
						% view.entity_id)
				free_view(view.entity_id)
			continue
		_reconcile_view(view, entity)
	_refresh_glints()
	_overlays.refresh_grid()
	_bars.refresh()


# Snaps one view to its entity.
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
	# The lists are emptied first: a view leaving the tree releases a pending lunge apex, which may resume the replay
	# right here, and it must find the world already without the old floor's views.
	var old := _views.duplicate()
	_views.clear()
	_by_id.clear()
	_glints.clear()
	_aura.clear()
	_hero_view = null
	_unfollow_equipment()
	for view: EntityView in old:
		if is_instance_valid(view):
			if view.get_parent() != null:
				view.get_parent().remove_child(view)
			view.queue_free()
	_bars.refresh()


func _follow_equipment(entity: Entity) -> void:
	_unfollow_equipment()
	if entity.equipment == null:
		return
	_hero_equipment = entity.equipment
	_hero_equipment.changed.connect(_on_hero_equipment_changed)


func _unfollow_equipment() -> void:
	if _hero_equipment != null and _hero_equipment.changed.is_connected(_on_hero_equipment_changed):
		_hero_equipment.changed.disconnect(_on_hero_equipment_changed)
	_hero_equipment = null


func _on_hero_equipment_changed() -> void:
	var view := hero_view()
	if view == null or _run == null:
		return
	view.refresh_look(_run.player)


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
	_fx.numbers_enabled = bool(Settings.get_value(Settings.DAMAGE_NUMBERS))
	_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	# Milestone 21 step 3: the aura's motes and the flare's ring follow Particles too (halved at Reduced, none at Off).
	_loot_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	# Milestone 21 step 4 (DECISIONS MJ5, MJ11): the droplets follow Particles; the Blood setting decides what is thrown
	# and left, and Off clears what lies on the floor and what still flies.
	_blood_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	# DECISIONS BL4: the bosses' aura follows Particles (halved at Reduced, none at Off).
	_aura_bursts.set_amount(int(Settings.get_value(Settings.PARTICLES)))
	var bleeding := int(Settings.get_value(Settings.BLOOD))
	if bleeding == Settings.BLOOD_OFF and _blood_level != Settings.BLOOD_OFF:
		_blood.clear()
		_blood_bursts.clear()
	_blood_level = bleeding
	# Milestone 20 step 5: the Light setting, its edge shade, and the flicker held still by Reduce flashing (or by the
	# screenshot tool, UiMotion.motion_held).
	var level := int(Settings.get_value(Settings.LIGHT))
	_light.set_level(level)
	_light.set_still(EntityView.reduce_flashing or UiMotion.motion_held)
	_light_version = -1
	var shade := 0.0
	if level == Settings.LIGHT_FULL:
		shade = EDGE_SHADE_FULL
	elif level == Settings.LIGHT_SOFT:
		shade = EDGE_SHADE_SOFT
	_screen_fx.set_edge_shade(shade)
	# Milestone 21 step 1 (DECISIONS MJ6): the world springs' clock follows the Animation speed (Fast ×1.5, Instant
	# off).
	UiSpring.world_rate = maxf(0.0, float(Settings.get_value(Settings.ANIMATION_SPEED)))


func _on_setting_changed(_key: StringName) -> void:
	_apply_settings()
