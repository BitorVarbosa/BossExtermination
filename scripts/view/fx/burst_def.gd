class_name BurstDef
extends Resource
## One burst of pixel particles (milestone 20 step 4; DECISIONS JU10; ARCHITECTURE §39.5; UI_DESIGN 32.5): how many
## squares of 1 or 2 canvas pixels it throws, how they move (speed, direction and spread, gravity, drag), how long they
## live and the palette colours they take. Bursts are data, so a look is tuned in its file
## (data/fx/bursts/<id>.tres) without touching PixelBurst, which loads them by id and never changes them (CLAUDE.md
## rule 4: content resources are shared). Presentation only: nothing here reaches a run.
##
## Speeds are canvas pixels per second, angles degrees (0 east, 90 south, -90 north: the canvas' y grows down),
## times seconds. Colours are palette colours drawn opaque, without blending: over a particle's life it steps through
## [member colors] (or keeps one of them, [member pick_colors]), and the emitter's tint multiplies them.

## The burst's stable id, its file name (data/fx/bursts/<id>.tres).
@export var id: StringName = &""
## How many particles at the Full setting: a random count from x to y (Reduced halves it).
@export var count: Vector2i = Vector2i(6, 10)
## The particle's side in canvas pixels: 1 or 2.
@export_range(1, 2) var size: int = 1
## The starting speed, from x to y.
@export var speed: Vector2 = Vector2(20.0, 40.0)
## The mean direction in degrees when the emitter gives none (or [member keep_angle]); with a direction (a hit's), the
## burst flies along it.
@export var angle: float = -90.0
## The spread around the direction, in degrees (360: every way).
@export var spread: float = 360.0
## Gravity in pixels per second squared (down; up when [member rises]).
@export var gravity: float = 0.0
## The share of its speed a particle loses per second (0: none; 4: most of it in a quarter second).
@export var drag: float = 0.0
## The lifetime in seconds, from x to y.
@export var life: Vector2 = Vector2(0.3, 0.5)
## The palette colours over a particle's life, in equal steps (no blending between them).
@export var colors: PackedColorArray = PackedColorArray([Color.WHITE])
## The particles float up: gravity pulls them up instead of down (embers, motes, bubbles, wisps).
@export var rises: bool = false
## A burst that flies to the HUD (PixelBurst.fly): coins, XP orbs, an item's icon.
@export var homing: bool = false

## Addition: how a particle is drawn: [code]&"square"[/code], [code]&"plus"[/code] (a 3×3 cross), [code]&"arc"[/code]
## (a zig-zag 1-px line along its motion), [code]&"bubble"[/code] (a square that pops into four dots at the end),
## [code]&"coin"[/code] (a square that turns edge-on and back) or [code]&"icon"[/code] (a flight's 16×16 texture).
## Addition (milestone 21 step 5): [code]&"petal"[/code] (a square that tumbles, now flat, now edge-on, each at its own
## pace while it flies, and lies flat) and [code]&"disc"[/code] (a round 3×3 coin, a plus, that turns edge-on while it
## moves and lies flat: a won bout's coins on the sand). Addition (2026-11-14, DECISIONS BL4): [code]&"wisp"[/code] (a
## square with a 1-px tail twice its side long behind its motion: a boss's ki).
@export var shape: StringName = &"square"
## Addition: where the particles start: [code]&"point"[/code] (within [member radius] of the origin),
## [code]&"ring"[/code] (on a circle of [member radius], flying outward) or [code]&"column"[/code] (anywhere along a
## horizontal span of 2 × [member radius] at the origin: a pillar's base). Addition (milestone 21 step 3):
## [code]&"rim"[/code] (anywhere on the ellipse of [member radius] × [member squash]: a loot glow's rim, the motes
## leaving it along the burst's angle).
@export var emit_shape: StringName = &"point"
## Addition (milestone 21 step 3): the height of a ring or a rim over its width (1: a circle; under 1 a ring lying on
## the floor, flattened, its outward motion flattened alike).
@export var squash: float = 1.0
## Addition: the start's jitter, the ring's radius or the column's half width, in canvas pixels.
@export var radius: float = 2.0
## Addition: the particles start over this many seconds instead of at once (a pillar's 0.8 s).
@export var duration: float = 0.0
## Addition: the origin's offset from the cell centre in canvas pixels (a pillar starts at the feet).
@export var offset: Vector2 = Vector2.ZERO
## Addition: falling particles land this many pixels below their start and stay there for the rest of their life (0:
## they never land).
@export var ground: float = 0.0
## Addition: the share of frames a particle is not drawn (a flicker; 0: steady).
@export_range(0.0, 1.0) var flicker: float = 0.0
## Addition: a sideways sway of this many pixels (curling wisps, rising bubbles; 0: none).
@export var wobble: float = 0.0
## Addition: each particle keeps one of [member colors], picked at random, instead of stepping through them.
@export var pick_colors: bool = false
## Addition: an ambient burst (motes, glints, embers over the map): the Reduced setting emits none.
@export var ambient: bool = false
## Addition: the burst keeps [member angle] even when the emitter gives a direction (a pillar, a ring, rising motes).
@export var keep_angle: bool = false
## Addition (milestone 21 step 4; UI_DESIGN 33.5): each particle lands on a floor line of its own, from x to y pixels
## under its start (a spray covering the victim's cell and the next one); (0, 0): every particle on [member ground].
@export var floor_lines: Vector2 = Vector2.ZERO
## Addition (milestone 21 step 4): the particle flies over the floor's plane. Its speed and direction move its point on
## the floor (so a blow up the screen sprays up the floor, not back to the victim's feet), and its height over that
## point, its floor line's distance at the start, rises by [member pop] and falls under [member gravity] until it lands.
## [member drag] slows its motion on the floor. Without a direction it sprays all round.
@export var floor_plane: bool = false
## Addition (milestone 21 step 4): a floor-plane particle's upward speed at its start, from x to y pixels a second.
@export var pop: Vector2 = Vector2.ZERO
## Addition (milestone 21 step 4): a particle that lands leaves a lasting mark: PixelBurst hands its landing to the
## callback of [method PixelBurst.set_landing] (BloodView's dots) and drops it.
@export var stains: bool = false
## Addition (milestone 21 step 5; UI_DESIGN 33.6): a particle that has a floor (a floor line, or [member ground]) casts
## a 1-px shadow on it, as wide as it, under where it will lie: it slides under the particle while it flies and lies
## under it once it landed, so a small particle (a petal, a coin) reads over a busy floor and shows its height.
@export var shadow: bool = false


## The colour of a particle at [param t] (0 to 1) of its life, or its own pick ([param pick], an index) when
## [member pick_colors].
func color_at(t: float, pick: int) -> Color:
	if colors.is_empty():
		return Color.WHITE
	if pick_colors:
		return colors[posmod(pick, colors.size())]
	var index := clampi(floori(t * colors.size()), 0, colors.size() - 1)
	return colors[index]
