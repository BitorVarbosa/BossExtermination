class_name VisualTimings
extends Resource
## Every replay and motion duration of DD's UI_DESIGN 8.2, plus the values of 3.8, 4.22, 8.1 and 8.3 the views need, in
## one tunable resource (DD's ARCHITECTURE §16; DECISIONS P1): the replay, the views and the tests read it, so no timing
## is a literal in code. The exported defaults are the binding table at Normal speed; a .tres may override them.
##
## BE (GDD §16.1, §16.4, §16.5): the island is drawn on 128-px cells at zoom 0.5, so every world-anchored distance is
## DD's ×4 in world pixels (lunges, bumps, recoils, drops, the tick shake, the missiles' speed) and every overlay
## distance DD's ×2 in canvas pixels (the numbers' rise and stacking, the camera shake). Times never change, but for
## the chained step (GDD §16.5: 0.14 s a cell under the fast-forward). DD's won bout and stairs are gone.

## Proposed: Move wave, isolated: every walker of the round moves together (SINE in-out; blocks as one beat).
@export var move_wave: float = 0.12

## Proposed: Move wave while chaining (a held key, run, travel or a buffered move): LINEAR. BE (GDD §16.5): 0.14 s a
## cell under the ×2.5 fast-forward that is always on while chaining (DD: 0.25, 0.10 s a cell).
@export var move_wave_chained: float = 0.35

## Proposed: Melee lunge out to the apex (QUAD out); the impacts play at the apex.
@export var lunge_out: float = 0.06

## Proposed: Melee lunge distance in world pixels, orthogonal (BE: DD's 11 ×4).
@export var lunge_distance: float = 44.0

## Proposed: Melee lunge distance in world pixels on each axis, diagonal (BE: 32 + 32).
@export var lunge_distance_diagonal: float = 32.0

## Proposed: Melee return (QUAD in, non-blocking).
@export var lunge_return: float = 0.08

## Proposed: The next melee attacker's lunge starts this long after the previous impact.
@export var next_attacker_delay: float = 0.05

## Proposed: Interaction bump (chest, stash chest) out (QUAD out, blocking, no impact).
@export var bump_out: float = 0.05

## Proposed: Interaction bump distance in world pixels (BE: 24).
@export var bump_distance: float = 24.0

## Proposed: Interaction bump back (QUAD in).
@export var bump_back: float = 0.07

## Proposed: Cast pulse before projectiles and self casts (QUAD out, blocking).
@export var cast_pulse: float = 0.05

## Proposed: Cast pulse recoil in world pixels, away from the aim (BE: 8).
@export var cast_recoil: float = 8.0

## Proposed: Cast pulse flash strength in the element colour.
@export var cast_flash_alpha: float = 0.40

## Proposed: Projectile speed in world pixels per second (18 cells per second), LINEAR (BE: 2,304).
@export var projectile_speed: float = 2304.0

## Proposed: Shortest projectile flight.
@export var projectile_min: float = 0.08

## Proposed: Longest projectile flight.
@export var projectile_max: float = 0.35

## Proposed: Blast burst on the area cells (QUAD out, non-blocking).
@export var blast_burst: float = 0.18

## Proposed: Starting alpha of the blast burst (it fades to 0).
@export var blast_alpha: float = 0.55

## Proposed: Self cast, total (linear).
@export var self_cast: float = 0.12

## Proposed: The blocking part of a self cast.
@export var self_cast_blocking: float = 0.06

## Proposed: When a self cast's auras attach.
@export var self_cast_aura_at: float = 0.05

## Proposed: Blink fade out (no slide, Unity F10).
@export var blink_out: float = 0.08

## Proposed: Blink fade in.
@export var blink_in: float = 0.08

## Proposed: Spawn (summon, drop, loot) fade-in (QUAD out, non-blocking).
@export var spawn_fade: float = 0.15

## Proposed: Spawn drop into place, in world pixels (BE: 8).
@export var spawn_drop: float = 8.0

## Proposed: Despawn (pickup, chest opened, corpse consumed) fade (linear, non-blocking).
@export var despawn_fade: float = 0.10

## Proposed: Hit flash (white through flash_white; with Reduce flashing a 1-px danger outline for as long).
@export var hit_flash: float = 0.08

## Proposed: Hit shake: the time of one offset step.
@export var shake_step: float = 0.03

## Proposed: Hit shake offsets in world pixels along the hit direction (a fixed pattern, no RNG; the rest pose is 0;
## BE: DD's ×4).
@export var shake_offsets: PackedFloat32Array = PackedFloat32Array([8.0, -8.0, 4.0, 0.0])

## Proposed: Crit shake offsets in world pixels.
@export var crit_shake_offsets: PackedFloat32Array = PackedFloat32Array([12.0, -12.0, 4.0, 0.0])

## Proposed: A death starts this long after the impact.
@export var death_delay: float = 0.10

## Proposed: Tint to the corpse grey (the body sprite only, never auras).
@export var corpse_tint: float = 0.15

## Proposed: World HP bar: the white loss ghost holds this long.
@export var bar_ghost_hold: float = 0.15

## Proposed: World HP bar: then drains over this (QUAD out).
@export var bar_ghost_drain: float = 0.30

## Proposed: Aura attach and detach fade at its beat (Unity E14).
@export var aura_fade: float = 0.12

## Proposed: Floating number rise in canvas pixels (CUBIC out; BE: 32).
@export var number_rise: float = 32.0

## Proposed: Floating number rise time.
@export var number_rise_time: float = 0.60

## Proposed: Floating number hold.
@export var number_hold: float = 0.10

## Proposed: Floating number fade.
@export var number_fade: float = 0.25

## Proposed: Crit number rise in pixels. Changed (milestone 20, UI_DESIGN 32.4): twice a hit number's rise (22 before).
@export var crit_rise: float = 64.0

## Proposed: Crit number rise time.
@export var crit_rise_time: float = 0.70

## Proposed: Crit number hold.
@export var crit_hold: float = 0.15

## Proposed: Crit number fade.
@export var crit_fade: float = 0.25

## Proposed: The white flash on a crit number.
@export var crit_text_flash: float = 0.06

## Proposed: A condition popup follows the hit's number by this much.
@export var condition_popup_delay: float = 0.10

## Proposed: A condition popup starts this many pixels higher than the number.
@export var condition_popup_lift: float = 24.0

## Proposed: A text spawned within this time of the previous one on the same entity starts higher (8.3).
@export var text_stack_window: float = 0.25

## Proposed: The stacking lift in pixels.
@export var text_stack_lift: float = 24.0

## Proposed: The stacking lift after a crit.
@export var text_stack_lift_crit: float = 40.0

## Proposed: At most this many texts per entity; the oldest fades early.
@export var max_texts_per_entity: int = 4

## Proposed: Noticed "!" and lost "?": hold.
@export var alert_hold: float = 0.40

## Proposed: Noticed "!" and lost "?": fade.
@export var alert_fade: float = 0.20

## Proposed: Pickup popups are staggered by this.
@export var pickup_stagger: float = 0.12

## Proposed: The "+80 XP" popup follows the death beat by this.
@export var xp_popup_delay: float = 0.15

## Proposed: "Level 4!" rises this many canvas pixels above the hero (GDD §16.7: 48).
@export var level_up_rise: float = 48.0

## Proposed: "Level 4!" rise time.
@export var level_up_time: float = 1.4

## Proposed: The hero's start-of-turn tick numbers are this far apart.
@export var tick_number_gap: float = 0.10

## Proposed: The fog cross-fades to the end-of-round field of view (8.1 step 5).
@export var fog_fade: float = 0.12

## Proposed: An entity entering or leaving the field of view fades in or out.
@export var view_fade: float = 0.12

## Proposed: Floor change: fade to void (blocking).
@export var floor_fade_out: float = 0.20

## Proposed: Floor change: fade in after the build; input returns afterwards, then the floor banner.
@export var floor_fade_in: float = 0.25

## Proposed: A saved leave fades to void, then the run summary.
@export var leave_fade: float = 0.40

## Proposed: Hero death: the screen darkens over this after the death beats.
@export var death_darken: float = 0.8

## Proposed: Hero death: how dark it gets.
@export var death_darken_alpha: float = 0.5

## Proposed: The run summary fades in over this after a death.
@export var summary_fade_in: float = 0.3

## Proposed: Any key after this skips the death wait.
@export var death_skip_after: float = 0.4

## Proposed: The camera anchor eases over this when the free rect changes (QUAD out, 3.8).
@export var camera_framing: float = 0.25

## Proposed: The camera eases over this after the hero's view jumps more than a cell (a blink).
@export var camera_blink: float = 0.20

## Proposed: The fast-forward divisor (6.8).
@export var fast_forward: float = 2.5

## Proposed: The shortest scaled duration (8.1 step 7).
@export var min_duration: float = 0.03

# --- Hit feel (milestone 20 step 3; DECISIONS JU7-JU9; UI_DESIGN 32.4) ---------------------------------------------

## Addition (JU7): the replay's clock holds this long at a hit by or on the hero's party.
@export var hit_stop_hit: float = 0.04

## Addition (JU7): the hold of a crit by or on the party.
@export var hit_stop_crit: float = 0.08

## Addition (JU7): the hold of a round's kill (once per round).
@export var hit_stop_kill: float = 0.10

## Addition (JU7): the hold of the hero's own death, before the darkening.
@export var hit_stop_death: float = 0.30

## Addition (JU7): holds are whole frames of this length (rounded down; a hold under one frame is none).
@export var hit_stop_frame: float = 1.0 / 60.0

## Addition (JU8, UI_DESIGN 32.4 as built): the trauma a hit on the hero adds to the camera's shake. Step 8 (tuning):
## 0.45 → 0.30. A single plain hit no longer shakes (0.36 px rounds to nothing; the band, the recoil, the danger number,
## the hurt cue and the hold mark it); two or three in one enemy phase tap 1 px. At 0.45 a melee round of three or four
## Goblin hits piled the trauma to 0.97, a 3-4 px shake for most of every enemy phase (docs/status/juice_tune.md).
@export var trauma_hit: float = 0.30

## Addition (JU8): the trauma of a crit on the hero, or of a hit taking a quarter of its maximum health at once.
@export var trauma_crit: float = 0.65

## Addition (JU8): the trauma of an area blast in view. Step 8 (tuning): 0.50 → 0.40, so an enemy's area spell that
## also hits the hero (blast and hit together) shakes 2 px, not 4.
@export var trauma_blast: float = 0.40

## Addition (JU8): the trauma of a champion's roar (its room carved open).
@export var trauma_roar: float = 0.75

## Addition (JU8): the trauma of the hero's death.
@export var trauma_death: float = 0.90

## Addition (milestone 22 step 3, the user's change to DECISIONS LV15: "entrance animation"): the boss's entrance at
## its first sight: it fades in over this many seconds as it drops [member boss_entrance_drop] px into its place.
@export var boss_entrance: float = 0.55

## Addition (milestone 22 step 3): the boss's entrance's drop, in pixels.
@export var boss_entrance_drop: float = 72.0

## Addition (JU8): the trauma lost per second.
@export var trauma_decay: float = 1.8

## Addition (JU8): the shake's offset at trauma 1 for Screen shake Gentle, in canvas pixels (GDD §16.4: 4).
@export var shake_gentle: float = 4.0

## Addition (JU8): the shake's offset at trauma 1 for Screen shake Full.
@export var shake_full: float = 8.0

## Addition (JU9): the defender's recoil away from the blow, in world pixels (GDD §16.4: 8).
@export var recoil_distance: float = 8.0

## Addition (JU9): the recoil of a crit.
@export var recoil_crit: float = 12.0

## Addition (JU9): the hero's recoil (crit or not), so the frame stays calm.
@export var recoil_hero: float = 4.0

## Addition (JU9): the recoil out (QUAD out).
@export var recoil_out: float = 0.04

## Addition (JU9): the recoil's spring back (BACK out).
@export var recoil_back: float = 0.08

## Addition (JU9): the kill's white flash (Reduce flashing: the danger outline for as long).
@export var kill_flash: float = 0.06

## Addition (JU9): a vanishing death's dithered dissolve, after the kill flash.
@export var dissolve: float = 0.30

## Addition (JU9): a hit or crit number is drawn this many canvas pixels higher for its first frame (BE: 4).
@export var number_pop: float = 4.0

## Addition (JU9): a crit number shakes this many canvas pixels sideways (BE: 2).
@export var crit_shake: float = 2.0

## Addition (JU9): for this long (one step of 0.03 s per offset), with its outline flash.
@export var crit_shake_time: float = 0.12

## Addition (UI_DESIGN 32.4): a heal number rises over this (slower than a hit's 0.60 s).
@export var heal_rise_time: float = 0.90

## Addition (JU9): the danger band on the side a hit on the hero came from.
@export var damage_band: float = 0.25

## Addition (JU9): the band's depth in canvas pixels.
@export var damage_band_depth: float = 3.0

## Addition (JU9): the low-health vignette's depth in canvas pixels.
@export var vignette_depth: float = 24.0

## Addition (JU9): a chest's lid pops: the open and closed drawings alternate once over this.
@export var chest_pop: float = 0.12

## Addition (milestone 20 step 5, JU12; UI_DESIGN 32.7): a fire, lightning or holy cast lights its area for this long.
@export var cast_light: float = 0.25

## Addition (JU12): the light round a caster at its cast, and round a single victim of a fire, lightning or holy hit,
## reaches this many cells (an area's impact reaches its farthest cell and 1.5 more).
@export var cast_light_reach: float = 2.0

## Addition (milestone 21 step 4; DECISIONS MJ5; UI_DESIGN 33.5): a corpse's pool spreads from its middle over this long.
@export var pool_spread: float = 0.6

# --- The boss (GDD §16.4, §16.9, §16.10) ---------------------------------------------------------------------------

## Addition: the boss's death holds the replay this long (the finale's hit-stop, as the hero's death; GDD §16.4).
@export var hit_stop_finale: float = 0.30

## BE (GDD §16.4): the hold of a boss hit (the boss hits the hero): 4 frames.
@export var hit_stop_boss_hit: float = 4.0 / 60.0

## BE (GDD §16.4): the trauma of a boss hit on the hero.
@export var trauma_boss_hit: float = 0.65

## BE phase D2 (GDD §16.9 "First sight": hit-stop 0.10 s): the hold of the boss's first sight (its banner's beat).
@export var hit_stop_first_sight: float = 0.10

## BE phase D2 (GDD §16.4 "BE events", §16.9): the trauma of a boss structure shattered.
@export var trauma_structure: float = 0.65

## BE phase D2 (GDD §16.5 "Dash (Charge)"): one cell of Charge's dash, LINEAR, ending in the lunge.
@export var dash_cell: float = 0.06

## BE phase D2: the dust motes kicked up on each dashed cell (GDD §16.5: 6), as a share of the dust burst's count.
@export var dash_dust: float = 0.75

## BE phase D2 (GDD §16.10 Victory, t from the boss's death beat): the summons crumble from this...
@export var victory_crumble_at: float = 0.30

## ...one after another, this far apart.
@export var victory_crumble_gap: float = 0.05

## BE phase D2 (GDD §16.10): the first of the motes' waves (boss colour turning gold) leaves at this...
@export var victory_motes_at: float = 0.30

## ...the next ones this far apart...
@export var victory_motes_gap: float = 0.40

## ...this many waves.
@export var victory_motes_waves: int = 3

## BE phase D2 (GDD §16.10): the hero's first hop of joy at this, the second this far after.
@export var victory_hop_at: float = 0.35
@export var victory_hop_gap: float = 0.45

## BE phase D2 (GDD §16.10): each hop rises this many world px (up in hop_up, down in hop_down seconds).
@export var victory_hop_height: float = 12.0
@export var victory_hop_up: float = 0.12
@export var victory_hop_down: float = 0.16

## BE phase D2 (GDD §16.7 ability unlock): the school motes burst round the hero this long after the level-up.
@export var unlock_motes_at: float = 0.30


## Proposed: A resource holding the UI_DESIGN values (its exported defaults).
static func defaults() -> VisualTimings:
	return VisualTimings.new()


## Proposed: [param seconds] divided by [param animation_speed] and, while [param fast], by fast_forward, never below
## min_duration; 0 at the Instant speed (8.1 step 7). A duration of 0 stays 0: "at once" gets no floor.
func scaled(seconds: float, animation_speed: float, fast: bool) -> float:
	if animation_speed <= 0.0:
		return 0.0
	return scaled_by(seconds, animation_speed * (fast_forward if fast else 1.0))


## Proposed addition: [param seconds] divided by [param divisor] (ReplayPlayer.time_scale(): the animation speed times
## the fast-forward while it is on), never below min_duration; 0 for a divisor of 0 (Instant) or a duration of 0.
func scaled_by(seconds: float, divisor: float) -> float:
	if seconds <= 0.0 or divisor <= 0.0:
		return 0.0
	return maxf(seconds / divisor, min_duration)


## Proposed: The flight time over [param distance_px]: distance / projectile_speed clamped to
## projectile_min..projectile_max.
func projectile_seconds(distance_px: float) -> float:
	if projectile_speed <= 0.0:
		return projectile_max
	return clampf(absf(distance_px) / projectile_speed, projectile_min, projectile_max)


## Proposed: The blocking time of [param attackers] chained melee attacks: lunge_out + (lunge_out + next_attacker_delay)
## × (N - 1) + lunge_return (three attackers: 0.36 s, 8.1 step 4); 0 without an attacker.
func melee_chain_seconds(attackers: int) -> float:
	if attackers <= 0:
		return 0.0
	return lunge_out + (lunge_out + next_attacker_delay) * (attackers - 1) + lunge_return


## Proposed addition: The base duration of one walked cell of a move wave: move_wave, or move_wave_chained while
## chaining (8.2: LINEAR, 0.10 s under the fast-forward that is always on while chaining).
func move_wave_seconds(chained: bool) -> float:
	return move_wave_chained if chained else move_wave


## Proposed addition: The length in pixels of a melee lunge along [param offset] (from the attacker's cell to the
## target's): lunge_distance orthogonally, lunge_distance_diagonal on each axis diagonally (8.2: 11 px, or 8 and 8).
func lunge_length(offset: Vector2i) -> float:
	if offset.x != 0 and offset.y != 0:
		return Vector2(lunge_distance_diagonal, lunge_distance_diagonal).length()
	return lunge_distance


## Addition (DECISIONS JU7): the hold of an impact whose Normal-speed hold is [param seconds]. Half when the hero's
## party has no part in it ([param party] false) or at the Fast speed ([param animation_speed] above 1; never a
## quarter), divided by the fast-forward while [param fast_forward_on] (a buffered command, a chain); rounded down to
## whole [member hit_stop_frame]s. 0 at the Instant speed, and when less than one frame is left.
func hit_stop_seconds(seconds: float, party: bool, animation_speed: float, fast_forward_on: bool) -> float:
	if seconds <= 0.0 or animation_speed <= 0.0:
		return 0.0
	var value := seconds
	if not party or animation_speed > 1.0 + 0.0001:
		value *= 0.5
	if fast_forward_on and fast_forward > 0.0:
		value /= fast_forward
	if hit_stop_frame <= 0.0:
		return value
	return floorf(value / hit_stop_frame + 0.0001) * hit_stop_frame


## Addition (DECISIONS JU8): the shake's offset at trauma 1 for the Screen shake [param level] (0 Off, 1 Gentle,
## 2 Full).
func shake_max(level: int) -> float:
	match level:
		1:
			return shake_gentle
		2:
			return shake_full
	return 0.0
