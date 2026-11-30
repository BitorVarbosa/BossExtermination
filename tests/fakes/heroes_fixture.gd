class_name HeroesFixture
extends RefCounted
## The heroes module's test world (BE phase B2): CombatFixture's headless run (registry, factory, recorder, damage and
## death services, an open floor) with the run seed's streams, and the Warden built by HeroBuilder from the shipped
## character.warden, its HeroState, BE's Experience (the Standard hunt rate unless given) and SkillPoints over the
## state wired as the run's services, and BE's kill rules (HuntRewards) and drops (CreatureDrops) installed on the run's hooks.
## Call [method dispose] at the end of every test.

## The combat world underneath.
var fx: CombatFixture
## The hero's progression.
var state: HeroState
## The Warden.
var hero: Entity
## BE's XP service (also run.experience).
var experience: Experience
## BE's attribute points (also run.points).
var points: SkillPoints


## The Warden at [param cell] on a [param width] × [param height] open floor, with the hunt XP multiplier [param rate].
static func make(cell: Vector2i = Vector2i(3, 3), rate: float = 0.8, width: int = 14, height: int = 14,
		run_seed: int = 12345) -> HeroesFixture:
	var fixture := HeroesFixture.new()
	fixture.fx = CombatFixture.make(run_seed, width, height)
	var session := fixture.fx.run
	session.seeds = SeedService.new(run_seed)
	fixture.state = HeroState.create(warden(), session.game, 15)
	fixture.hero = HeroBuilder.build(fixture.state, session.factory, cell)
	session.player = fixture.hero
	fixture.experience = Experience.for_hero(fixture.state, rate, session.recorder)
	fixture.points = SkillPoints.for_hero(fixture.state)
	if session.experience != null:
		session.experience.dispose()
	if session.points != null:
		session.points.dispose()
	session.experience = fixture.experience
	session.points = fixture.points
	HuntRewards.install(session.hooks)
	CreatureDrops.install(session.hooks, rules(), session.game.gold_item)
	return fixture


## The shipped Warden.
static func warden() -> CharacterDef:
	return DB.character(&"character.warden")


## The shipped affix rules.
static func rules() -> AffixRules:
	return DB.get_def(AffixRules.ID) as AffixRules


## The run.
func run() -> RunSession:
	return fx.run


## The stat value of [param id] on the hero.
func stat(id: StringName) -> float:
	return hero.stats.value(DB.get_def(id) as StatDef)


## Every event recorded since the last call (CombatFixture.events).
func events() -> Array[VisualEvent]:
	return fx.events()


## Breaks the reference cycles.
func dispose() -> void:
	if state != null:
		state.hero = null
	state = null
	hero = null
	experience = null
	points = null
	if fx != null:
		fx.dispose()
	fx = null
