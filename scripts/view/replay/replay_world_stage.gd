class_name ReplayWorldStage
extends ReplayStage
## The replay's stage on the real world (FILE_MANIFEST contract 5): every call goes to the WorldView and its views,
## effects, fog and camera, by entity id and cell. BE: the views and the world effects take world pixels (Grid.CELL),
## the floating texts and missiles overlay pixels (world × 0.5, WorldView.cell_to_overlay) and the particles DD's
## units (WorldView.burst_point); a view far from the camera may not exist (lazy views: [method has_views]). It holds
## no state of its own and tolerates what is missing (a view already freed, a layer the world does not have), so the
## replay never fails because the picture lost a node.

## Proposed: The world it draws on.
var world: WorldView


## Proposed: A stage drawing on [param world_view].
func _init(world_view: WorldView = null) -> void:
	world = world_view


## BE: the world draws views lazily, so a missing view is a far one.
func has_views() -> bool:
	return _has_world()


## WorldView.set_timings (the views, effects and camera), else FxLayer.set_timings.
func set_timings(visual_timings: VisualTimings) -> void:
	if _has_world() and _takes(world, &"set_timings", 1):
		world.call(&"set_timings", visual_timings)
		return
	var fx := _fx()
	if fx != null:
		fx.set_timings(visual_timings)


## WorldView.spawn_view.
func spawn(entity: Entity, cell: Vector2i) -> void:
	if _has_world() and entity != null:
		world.spawn_view(entity, cell)


## EntityView.fade_in.
func fade_in(id: int, duration: float, drop: float) -> void:
	var view := _view(id)
	if view != null:
		view.fade_in(duration, drop)


## EntityView.fade_out.
func fade_out(id: int, duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.fade_out(duration)


## WorldView.free_view.
func free_view(id: int) -> void:
	if _has_world():
		world.free_view(id)


## EntityView.walk_to toward the cell centre (LINEAR when chained and the view takes it).
func walk(id: int, cell: Vector2i, duration: float, linear: bool) -> void:
	var view := _view(id)
	if view == null:
		return
	# The chained wave's LINEAR easing needs walk_to's third parameter (a request to M11): pass it when it exists.
	if _takes(view, &"walk_to", 3):
		view.call(&"walk_to", world.cell_to_world(cell), duration, linear)
	else:
		view.walk_to(world.cell_to_world(cell), duration)


## EntityView.snap_to the cell centre.
func snap(id: int, cell: Vector2i) -> void:
	var view := _view(id)
	if view != null:
		view.snap_to(world.cell_to_world(cell))


## EntityView.lunge_toward (its apex signal is not awaited: the replay owns the clock).
func lunge(id: int, cell: Vector2i, out_duration: float, back_duration: float, distance: float) -> void:
	var view := _view(id)
	if view != null:
		view.lunge_toward(world.cell_to_world(cell), out_duration, back_duration, distance)


## EntityView.bump_toward.
func bump(id: int, cell: Vector2i, out_duration: float, back_duration: float, distance: float) -> void:
	var view := _view(id)
	if view != null:
		view.bump_toward(world.cell_to_world(cell), out_duration, back_duration, distance)


## EntityView.cast_pulse away from the aim cell centre.
func cast_pulse(id: int, aim: Vector2i, color: Color, duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.cast_pulse(world.cell_to_world(aim), color, duration)


## EntityView.teleport_to the cell centre.
func teleport(id: int, cell: Vector2i) -> void:
	var view := _view(id)
	if view != null:
		view.teleport_to(world.cell_to_world(cell))


## BE (GDD §16.4): a death's remains: WorldView.add_remains on the cell of [param id]'s view by its [param body]
## (DD's blood waits; the other parameters are kept for it).
func blood(id: int, body: StringName = &"", _direction: Vector2 = Vector2.ZERO, _seconds: float = 0.0,
		_gush: bool = false) -> void:
	if _has_world():
		world.add_remains(id, body)


## Addition (milestone 21 step 4): WorldView.bleed.
func bleed(id: int, body: StringName, direction: Vector2, share: float, crit: bool, tick: bool,
		droplets: bool) -> void:
	if _has_world():
		world.bleed(id, body, direction, share, crit, tick, droplets)


## EntityView.become_corpse (with the scaled tint when the view takes it).
func corpse(id: int, duration: float) -> void:
	var view := _view(id)
	if view == null:
		return
	if _takes(view, &"become_corpse", 1):
		view.call(&"become_corpse", duration)
	else:
		view.become_corpse()


## EntityView.shake (with the scaled step when the view takes it).
func shake(id: int, strength: float, direction: Vector2, step_seconds: float) -> void:
	var view := _view(id)
	if view == null:
		return
	if _takes(view, &"shake", 3):
		view.call(&"shake", strength, direction, step_seconds)
	else:
		view.shake(strength, direction)


## EntityView.flash (with the scaled duration when the view takes it).
func flash(id: int, color: Color, duration: float) -> void:
	var view := _view(id)
	if view == null:
		return
	if _takes(view, &"flash", 2):
		view.call(&"flash", color, duration)
	else:
		view.flash(color)


## EntityView.set_displayed_hp.
func set_hp(id: int, current: float, maximum: float) -> void:
	var view := _view(id)
	if view != null:
		view.set_displayed_hp(current, maximum)


## EntityView.set_attachment (with the scaled fade when the view takes it).
func set_attachment(id: int, tag: StringName, on: bool, duration: float) -> void:
	var view := _view(id)
	if view == null:
		return
	if _takes(view, &"set_attachment", 3):
		view.call(&"set_attachment", tag, on, duration)
	else:
		view.set_attachment(tag, on)


## EntityView.set_conditions.
func set_conditions(id: int, ids: Array[StringName]) -> void:
	var view := _view(id)
	if view != null:
		view.set_conditions(ids)


## EntityView.set_open(true).
func set_open(id: int) -> void:
	var view := _view(id)
	if view != null:
		view.set_open(true)


## EntityView.refresh_look.
func refresh_look(id: int, entity: Entity) -> void:
	var view := _view(id)
	if view != null and entity != null:
		view.refresh_look(entity)


## EntityView.set_hidden_by_fog, fading over the replay's scaled duration.
func set_fogged(id: int, fogged: bool, duration: float = -1.0) -> void:
	var view := _view(id)
	if view != null:
		view.set_hidden_by_fog(fogged, duration)


## FxLayer.spawn_text at the cell centre.
func text(style: StringName, label: String, cell: Vector2i, color: Color, subject_id: int) -> void:
	var fx := _fx()
	if fx != null:
		fx.spawn_text(style, label, world.cell_to_overlay(cell), color, subject_id)


## FxLayer.fire_projectile between the cell centres (its arrival signal is not awaited).
func projectile(from_cell: Vector2i, to_cell: Vector2i, sprite: Texture2D, duration: float) -> void:
	var fx := _fx()
	if fx != null:
		fx.fire_projectile(world.cell_to_overlay(from_cell), world.cell_to_overlay(to_cell), sprite, duration)


## FxLayer.blast.
func blast(cells: Array[Vector2i], color: Color, duration: float) -> void:
	var fx := _fx()
	if fx != null:
		fx.blast(cells, color, duration)


## FxLayer.impact.
func impact(cells: Array[Vector2i], texture: Texture2D, duration: float) -> void:
	var fx := _fx()
	if fx != null:
		fx.impact(cells, texture, duration)


## FogView.fade_to_current.
func fog_fade(duration: float) -> void:
	if not _has_world():
		return
	var fog := world.fog()
	if fog != null:
		fog.fade_to_current(duration)


## WorldView.fade_to_void.
func fade_to_void(duration: float) -> void:
	if _has_world():
		world.fade_to_void(duration)


## WorldView.fade_from_void.
func fade_from_void(duration: float) -> void:
	if _has_world():
		world.fade_from_void(duration)


## WorldView.rebuild.
func rebuild(dfloor: WorldMap) -> void:
	if _has_world() and dfloor != null:
		world.rebuild(dfloor)


## Addition (DECISIONS CH11): WorldView.redraw_terrain (views and fog kept; DD's champion room carving asked it,
## which BE phase A2 removed).
func redraw_terrain(dfloor: WorldMap) -> void:
	if _has_world() and dfloor != null:
		world.redraw_terrain(dfloor)


## CameraRig.follow on the view.
func follow_hero(id: int) -> void:
	var camera := _camera()
	var view := _view(id)
	if camera != null and view != null:
		camera.follow(view)


## CameraRig.snap.
func camera_snap() -> void:
	var camera := _camera()
	if camera != null:
		camera.snap()


## CameraRig.kick (a crit's trauma).
func camera_kick(direction: Vector2) -> void:
	var camera := _camera()
	if camera != null:
		camera.kick(direction)


## WorldView.reconcile.
func reconcile() -> void:
	if _has_world():
		world.reconcile()


## EntityView.snap_to its target for every view still animating (which also ends its fades, tints and flashes), and
## every missile in flight lands (FxLayer.land_projectiles). Floating texts stay: they are the remaining numbers of 6.8,
## spawned at their positions.
func finish_motions() -> void:
	if not _has_world():
		return
	for view: EntityView in world.views():
		if is_instance_valid(view) and view.is_animating():
			view.snap_to(view.target_position())
	var fx := _fx()
	if fx != null:
		fx.land_projectiles()


## EntityView.cell.
func view_cell(id: int) -> Vector2i:
	var view := _view(id)
	return view.cell if view != null else NO_CELL


## Not EntityView.fog_hidden.
func is_shown(id: int) -> bool:
	var view := _view(id)
	return view == null or not view.fog_hidden


## The cell's centre through the world's canvas transform (the camera included); -1 without a world in the tree.
func canvas_x(cell: Vector2i) -> float:
	if not _has_world() or not world.is_inside_tree():
		return -1.0
	return (world.get_global_transform_with_canvas() * WorldView.cell_center(cell)).x


## WorldView.set_held.
func set_held(on: bool) -> void:
	if _has_world():
		world.set_held(on)


## EntityView.recoil from the attacker's cell centre.
func recoil(id: int, from_cell: Vector2i, crit: bool, out_duration: float, back_duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.recoil(world.cell_to_world(from_cell), crit, out_duration, back_duration)


## EntityView.kill_flash.
func kill_flash(id: int, duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.kill_flash(duration)


## EntityView.dissolve.
func dissolve(id: int, duration: float, delay: float) -> void:
	var view := _view(id)
	if view != null:
		view.dissolve(duration, delay)


## EntityView.play_open.
func open_motion(id: int, chest_duration: float, door_duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.play_open(chest_duration, door_duration)


## CameraRig.add_trauma.
func camera_trauma(amount: float, direction: Vector2) -> void:
	var camera := _camera()
	if camera != null:
		camera.add_trauma(amount, direction)


## ScreenFx.damage_band.
func damage_band(toward: Vector2, duration: float) -> void:
	if not _has_world():
		return
	var fx := world.screen_fx()
	if fx != null and is_instance_valid(fx):
		fx.damage_band(toward, duration)


## PixelBurst.emit at the cell's centre (milestone 21 step 4: the burst the Blood setting allows,
## WorldView.burst_for).
func burst(burst_id: StringName, cell: Vector2i, direction: Vector2, tint: Color, amount: float) -> void:
	var bursts := _bursts()
	if bursts != null:
		bursts.emit(world.burst_for(burst_id), WorldView.burst_point(cell), direction, tint, amount)


## PixelBurst.fly from the cell's centre to WorldView.fly_target (the HUD's point); false without either.
func fly(kind: StringName, burst_id: StringName, from_cell: Vector2i, count: int, texture: Texture2D,
		on_landed: Callable) -> bool:
	var bursts := _bursts()
	if bursts == null:
		return false
	var target := world.fly_target(kind)
	if target == WorldView.NO_TARGET:
		return false
	return bursts.fly(burst_id, WorldView.burst_point(from_cell), target, on_landed, count, texture)


## EntityView.dither_fade.
func dither(id: int, out: bool, duration: float) -> void:
	var view := _view(id)
	if view != null:
		view.dither_fade(out, duration)


## WorldView.flash_light.
func light_flash(cell: Vector2i, element: StringName, radius_cells: float, duration: float) -> void:
	if _has_world():
		world.flash_light(cell, element, radius_cells, duration)


## WorldView.flare_loot (milestone 21 step 3).
func loot_flare(id: int, _rarity: int) -> void:
	if _has_world():
		world.flare_loot(id)


# Whether [param view]'s [param method] takes at least [param count] arguments. The optional duration and easing
# parameters of EntityView (walk_to's linear, the scaled durations of shake, flash, become_corpse and set_attachment)
# are additions M11 makes while this module is written in parallel: they are passed when they exist, so the replay
# runs against either version of the view.
static func _takes(view: Object, method: StringName, count: int) -> bool:
	return view.has_method(method) and view.get_method_argument_count(method) >= count


func _has_world() -> bool:
	return world != null and is_instance_valid(world)


func _view(id: int) -> EntityView:
	if not _has_world() or id == 0:
		return null
	var view := world.view_of(id)
	return view if view != null and is_instance_valid(view) else null


func _fx() -> FxLayer:
	if not _has_world():
		return null
	var fx := world.fx()
	return fx if fx != null and is_instance_valid(fx) else null


func _bursts() -> PixelBurst:
	if not _has_world():
		return null
	var bursts := world.bursts()
	return bursts if bursts != null and is_instance_valid(bursts) else null


func _camera() -> CameraRig:
	if not _has_world():
		return null
	var camera := world.camera()
	return camera if camera != null and is_instance_valid(camera) else null
