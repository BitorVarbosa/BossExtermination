class_name BossPhaseContext
extends RefCounted
## The payload of a boss entering a later phase (GDD §12.2 "Phases", §12.7 phase 2 "On enter"): PhasePassive builds
## one when the boss crosses a phase's HP threshold and dispatches it on the run's hooks (RunSession.hooks) as
## [constant PHASE_ENTERED], after the phase's kit, stats and passives changed and its banner was recorded. The rules
## that react live elsewhere: the WorldDirector raises the standing structures' undead for Morvath's
## [code]&"graveyards_raise"[/code]. OBSERVE handlers only; nothing cancels a phase. The bosses module (B6) owns it.

## The run-wide hook kind (RunSession.hooks): a boss entered a later phase.
const PHASE_ENTERED := &"boss_phase_entered"

## The run resolving the hit that started the phase.
var run: RunSession
## The boss.
var boss: Entity
## The phase number it entered (2 for phase 2).
var phase_index: int = 2
## The phase it entered.
var phase: BossPhase
