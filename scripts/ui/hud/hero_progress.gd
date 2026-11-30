class_name HeroProgress
extends RefCounted
## BE phase B7b: the hero's name, level, XP and unspent attribute points as the HUD, the tooltips and the windows read
## them: a hunt's from its HeroState (WorldSession.hero_state, and its character's name), a bare run's from its profile
## (DD's PlayerProfile, the engine's tests). DD's HUD read the profile alone; the hunt has none, so the HUD reads here
## until phase C rewrites it (C3). Pure reads, never instantiated.


## The hero's level in [param run] (1 without a hero).
static func level(run: RunSession) -> int:
	var hunt := run as WorldSession
	if hunt != null:
		return hunt.hero_state.level if hunt.hero_state != null else 1
	return run.profile.level if run != null and run.profile != null else 1


## The hero's XP toward its next level in [param run] (0 without a hero).
static func xp(run: RunSession) -> int:
	var hunt := run as WorldSession
	if hunt != null:
		return hunt.hero_state.xp if hunt.hero_state != null else 0
	return run.profile.xp if run != null and run.profile != null else 0


## The hero's unspent attribute points in [param run].
static func points(run: RunSession) -> int:
	var hunt := run as WorldSession
	if hunt != null:
		return hunt.hero_state.unspent if hunt.hero_state != null else 0
	return run.profile.skill_points if run != null and run.profile != null else 0


## The hero's name in [param run]: a hunt's character, a bare run's profile ("" without one).
static func hero_name(run: RunSession) -> String:
	var hunt := run as WorldSession
	if hunt != null:
		return hunt.character.display_name if hunt.character != null else ""
	return run.profile.name if run != null and run.profile != null else ""


## True when [param run] has a hero whose progress can be read (a hunt's HeroState, or a bare run's profile).
static func has_hero(run: RunSession) -> bool:
	var hunt := run as WorldSession
	if hunt != null:
		return hunt.hero_state != null
	return run != null and run.profile != null
