class_name ReplayStage
extends RefCounted
## Everything the replay asks of the world, in one narrow interface (FILE_MANIFEST contract 5: the replay drives only
## the WorldView / EntityView / FxLayer / FogView / CameraRig methods named there, and never game state). The replay
## speaks in entity ids, cells and scaled durations; ReplayWorldStage turns that into calls on the real views, and the
## tests put a recording stage in its place, so the replay's timing and bookkeeping are tested without the world and
## stay independent of the views' own signatures. This base draws nothing: the stage of a replay bound to no world.

## Proposed: The "no cell" value of [method view_cell].
const NO_CELL := Vector2i(-1, -1)


## BE (GDD §18.8): whether this stage draws views lazily, so an entity without a view is a far one (the world stage);
## false here and on the tests' recording stages, where every entity the replay meets has its view.
func has_views() -> bool:
	return false


## Proposed: The durations the world's effects use (FxLayer.set_timings: the replay's resource).
func set_timings(_visual_timings: VisualTimings) -> void:
	pass


## Proposed: Creates the view of [param _entity] on [param _cell] (a SPAWN).
func spawn(_entity: Entity, _cell: Vector2i) -> void:
	pass


## Proposed: Fades view [param _id] in over [param _duration], dropping [param _drop] px into place (0: at once).
func fade_in(_id: int, _duration: float, _drop: float) -> void:
	pass


## Proposed: Fades view [param _id] out over [param _duration] (a despawn, a vanishing death, a blink's first half).
func fade_out(_id: int, _duration: float) -> void:
	pass


## Proposed: Frees view [param _id].
func free_view(_id: int) -> void:
	pass


## Proposed: Walks view [param _id] to [param _cell] over [param _duration]; [param _linear] for a chained wave (no stop
## at cell centres), else SINE in-out.
func walk(_id: int, _cell: Vector2i, _duration: float, _linear: bool) -> void:
	pass


## Proposed: Puts view [param _id] on [param _cell] at once, in its rest pose (a skip, the Instant speed).
func snap(_id: int, _cell: Vector2i) -> void:
	pass


## Proposed: The melee lunge of view [param _id] toward [param _cell]: out over [param _out_duration], back over
## [param _back_duration], [param _distance] px.
func lunge(_id: int, _cell: Vector2i, _out_duration: float, _back_duration: float, _distance: float) -> void:
	pass


## Proposed: The interaction bump of view [param _id] toward [param _cell] (no impact).
func bump(_id: int, _cell: Vector2i, _out_duration: float, _back_duration: float, _distance: float) -> void:
	pass


## Proposed: The cast pulse of view [param _id] away from [param _aim] in [param _color] over [param _duration] (a self
## cast: the aim is its own cell, so no recoil).
func cast_pulse(_id: int, _aim: Vector2i, _color: Color, _duration: float) -> void:
	pass


## Proposed: Moves view [param _id] to [param _cell] at once (the jump of a blink, between its fades).
func teleport(_id: int, _cell: Vector2i) -> void:
	pass


## Proposed: Turns view [param _id] into a corpse (tint over [param _duration], corpse layer).
func corpse(_id: int, _duration: float) -> void:
	pass


## Addition (DECISIONS CU32): blood where the living thing of view [param _id] died (the world's blood layer).
## Addition (milestone 21 step 4; DECISIONS MJ5): [param _body] (VisualFacts) names its matter (empty: by its kind, as
## before), [param _direction] is its killing blow (zero: none), its pool spreads over [param _seconds] (0: at once: the
## Instant speed, a skip) and, with [param _gush], gushes droplets along the blow (only where the player sees it).
func blood(_id: int, _body: StringName = &"", _direction: Vector2 = Vector2.ZERO, _seconds: float = 0.0,
		_gush: bool = false) -> void:
	pass


## Addition (milestone 21 step 4; DECISIONS MJ5; UI_DESIGN 33.5): a hit's matter on view [param _id]: its body's
## ([param _body], VisualFacts) blood, ichor or bone thrown along [param _direction] (zero: a tick, all round), scaled by
## the [param _share] of its max HP the hit took, a [param _crit] or a [param _tick]; a heavy hit's splatter and wall
## splash. [param _droplets] false at the Instant speed or in a skip: only the decals then, at once. The world applies
## the Blood and Particles settings. The replay calls it only where the player sees the victim.
func bleed(_id: int, _body: StringName, _direction: Vector2, _share: float, _crit: bool, _tick: bool,
		_droplets: bool) -> void:
	pass


## Proposed: The hit shake of view [param _id]: [param _strength] px along [param _direction] (zero: no direction),
## [param _step_seconds] per offset of the pattern.
func shake(_id: int, _strength: float, _direction: Vector2, _step_seconds: float) -> void:
	pass


## Proposed: The hit flash of view [param _id] in [param _color] for [param _duration].
func flash(_id: int, _color: Color, _duration: float) -> void:
	pass


## Proposed: The HP view [param _id] shows (its bar changes now).
func set_hp(_id: int, _current: float, _maximum: float) -> void:
	pass


## Proposed: Turns the aura [param _tag] of view [param _id] on or off, fading over [param _duration].
func set_attachment(_id: int, _tag: StringName, _on: bool, _duration: float) -> void:
	pass


## Proposed: The condition ids whose badges view [param _id] shows.
func set_conditions(_id: int, _ids: Array[StringName]) -> void:
	pass


## Proposed: Opens the chest of view [param _id].
func set_open(_id: int) -> void:
	pass


## Proposed: Rebuilds the look of view [param _id] from [param _entity] (a pile after a partial pickup).
func refresh_look(_id: int, _entity: Entity) -> void:
	pass


## Proposed: Hides or reveals view [param _id] for the field of view (UI_DESIGN 8.1 step 5), fading over
## [param _duration] (the replay's scaled view_fade; 0 at once; negative: the view's own default).
func set_fogged(_id: int, _fogged: bool, _duration: float = -1.0) -> void:
	pass


## Proposed: A floating text in [param _style] (FloatingText.STYLE_*) over [param _cell], stacked per
## [param _subject_id].
func text(_style: StringName, _label: String, _cell: Vector2i, _color: Color, _subject_id: int) -> void:
	pass


## Proposed: A missile from [param _from_cell] to [param _to_cell] flying [param _duration].
func projectile(_from_cell: Vector2i, _to_cell: Vector2i, _sprite: Texture2D, _duration: float) -> void:
	pass


## Proposed: The blast burst over [param _cells] in [param _color] for [param _duration].
func blast(_cells: Array[Vector2i], _color: Color, _duration: float) -> void:
	pass


## Addition (DECISIONS CU19; UI_DESIGN 28.3): a skill's impact sprite [param _texture] on each of [param _cells] for
## [param _duration] (alpha 1 to 0, QUAD out, non-blocking).
func impact(_cells: Array[Vector2i], _texture: Texture2D, _duration: float) -> void:
	pass


## Proposed: Cross-fades the fog to the floor's current field of view over [param _duration].
func fog_fade(_duration: float) -> void:
	pass


## Proposed: Fades the world to void over [param _duration] (a floor change).
func fade_to_void(_duration: float) -> void:
	pass


## Proposed: Fades the world back in over [param _duration].
func fade_from_void(_duration: float) -> void:
	pass


## Proposed: Builds [param _dfloor] and drops every view (behind the floor change's curtain).
func rebuild(_dfloor: WorldMap) -> void:
	pass


## Addition (DECISIONS CH11; ARCHITECTURE §33.7): redraws the terrain of [param _dfloor], keeping every view, the fog
## and the camera (DD's champion room carving asked it, which BE phase A2 removed).
func redraw_terrain(_dfloor: WorldMap) -> void:
	pass


## Proposed: The camera follows view [param _id] (the hero).
func follow_hero(_id: int) -> void:
	pass


## Proposed: The camera jumps to its framed position (run start, the hero's spawn, a floor change).
func camera_snap() -> void:
	pass


## Proposed: The screen kick away from a hit along [param _direction]. Since milestone 20 a crit's trauma
## ([method camera_trauma]); the replay itself calls camera_trauma.
func camera_kick(_direction: Vector2) -> void:
	pass


## Proposed: Snaps every view to the simulation (UI_DESIGN 8.1 step 6).
func reconcile() -> void:
	pass


## Proposed addition: Ends at once every motion still running, so the picture is the post-round one (skip_to_end, 6.8:
## "remaining motions complete instantly"): walks, lunges and casts reach their rest pose, fades and tints their end,
## missiles land.
func finish_motions() -> void:
	pass


## Proposed: The cell view [param _id] shows, or [constant NO_CELL] without a view.
func view_cell(_id: int) -> Vector2i:
	return NO_CELL


## Proposed addition: Whether view [param _id] is shown now (not hidden by the fog); true without a view. The replay
## adopts with it the views it did not create.
func is_shown(_id: int) -> bool:
	return true


## Addition (DECISIONS JU5; ARCHITECTURE §39.3): the x on the canvas of [param _cell]'s centre, where a world cue
## pans from; negative when the stage has no canvas (the sound plays at the centre).
func canvas_x(_cell: Vector2i) -> float:
	return -1.0


# --- Hit feel (milestone 20 step 3; DECISIONS JU7-JU9; ARCHITECTURE §39.4) -----------------------------------------


## Addition (JU7): the hit-stop holds the picture while [param _on] (the views' motions, fades and flashes and the
## missiles in flight stop; the camera's shake goes on), and releases it.
func set_held(_on: bool) -> void:
	pass


## Addition (JU9): view [param _id] recoils from a blow struck from [param _from_cell] ([param _crit]: farther; the
## view picks its distance): out over [param _out_duration], back over [param _back_duration].
func recoil(_id: int, _from_cell: Vector2i, _crit: bool, _out_duration: float, _back_duration: float) -> void:
	pass


## Addition (JU9): the kill's white flash on view [param _id] for [param _duration].
func kill_flash(_id: int, _duration: float) -> void:
	pass


## Addition (JU9): view [param _id] dissolves over [param _duration] after [param _delay] (a vanishing death); the
## replay frees it afterwards.
func dissolve(_id: int, _duration: float, _delay: float) -> void:
	pass


## Addition (JU9): the motion of view [param _id]'s opening, after [method set_open]: a chest's lid pop over
## [param _chest_duration], a champion's door shake over [param _door_duration].
func open_motion(_id: int, _chest_duration: float, _door_duration: float) -> void:
	pass


## Addition (JU8): adds [param _amount] of trauma to the camera's shake, leaning along [param _direction] (the blow,
## attacker to victim; zero for none).
func camera_trauma(_amount: float, _direction: Vector2) -> void:
	pass


## Addition (JU9): the hero's damage band on the edges facing [param _toward] (from the hero to its attacker; zero:
## every edge) for [param _duration].
func damage_band(_toward: Vector2, _duration: float) -> void:
	pass


# --- Particles (milestone 20 step 4; DECISIONS JU10, JU11; ARCHITECTURE §39.5) ---------------------------------------


## Addition (JU10): the burst [param _burst_id] (ReplayBursts) from [param _cell]'s centre, along [param _direction]
## (zero: its own), its colours multiplied by [param _tint], its count scaled by [param _amount].
func burst(_burst_id: StringName, _cell: Vector2i, _direction: Vector2, _tint: Color, _amount: float) -> void:
	pass


## Addition (JU11): sends the burst [param _burst_id] ([param _count] particles; an item's [param _texture]) from
## [param _from_cell] to the HUD's [param _kind] target (Hud.fly_target: &"gold", &"bag", &"xp"); [param _on_landed]
## runs once when it lands. Returns whether anything flies: false (the base, no world, Particles Off, no HUD) means
## the HUD shows the value at once.
func fly(_kind: StringName, _burst_id: StringName, _from_cell: Vector2i, _count: int, _texture: Texture2D,
		_on_landed: Callable) -> bool:
	return false


# --- Light and shaders (milestone 20 step 5; DECISIONS JU12, JU13; ARCHITECTURE §39.6) ---------------------------------


## Addition (JU13): a dithered fade of [param _id]'s view (the dissolve's Bayer order instead of alpha): [param _out]
## its pixels go (a blink's start, a despawn), else they come back (a blink's landing), over [param _duration].
func dither(_id: int, _out: bool, _duration: float) -> void:
	pass


## Addition (JU12): a fire, lightning or holy cast lights its area: a flash of [param _element]'s light round
## [param _cell] reaching [param _radius_cells] cells for [param _duration] seconds (other elements light nothing).
func light_flash(_cell: Vector2i, _element: StringName, _radius_cells: float, _duration: float) -> void:
	pass


# --- Loot aura (milestone 21 step 3; DECISIONS MJ4; ARCHITECTURE §40.4) ----------------------------------------------


## Addition (MJ4): the pile of view [param _id] flares as it first comes into view, its best found item of
## [param _rarity] (Enums.Rarity, Rare or better): its glow grows with a bounce, a ring of motes bursts out, a
## Legendary's beam shoots up (WorldView.flare_loot). The replay plays the chime itself.
func loot_flare(_id: int, _rarity: int) -> void:
	pass
