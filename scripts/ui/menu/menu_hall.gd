class_name MenuHall
extends Control
## The main menu's hall (milestone 18 step 4; DECISIONS SK12, SK13; ARCHITECTURE §38.5; UI_DESIGN 31.6): a stone hall
## of DCSS tiles at 1:1 behind the whole home screen, lit by dithered torchlight. It exists so the menu has a
## background that changes every day with the dungeon: the hall is dressed as today's daily's first-floor biome (its
## walls, floors, stairs and tint, a statue picked for it), and the selected hero stands below the stairs with up to two
## members of their last party.
##
## The composition is UI_DESIGN 31.6's 30 × 17 cells (a north wall with three torches and two banners, four statues
## around the stairs, columns, a chest, corridors running east and west into the dark where a bat, a goblin and a rat
## lurk, a south exit), extended with walls, the corridor rows and the south exit to fill any canvas. Which drawing goes
## on which cell comes from a hash of the day key and the cell (never an RNG stream: rule 3), so everyone sees the
## same hall that day. The light is a canvas shader (menu_hall_light.gdshader) on the tile layer, the dolls standing in
## it sharing its material; the dust motes are drawn above it, unlit.
##
## Placement: the stairs' column sits 34 px right of the middle of the gap between the two menu columns
## ([method columns]), as on the reference canvas (960×540: x 448 to 480), moved left only as far as keeping the
## party's three cells inside the gap needs (800×450); the 540-tall reference is centred vertically on the canvas.
##
## Motion (SK13): each torch steps among 90 %, 100 % and 108 % every 0.10 to 0.25 s on the hall's own unseeded
## presentation RNG, the stairs' glow breathes ±12 % over 4 s, 12 dust motes drift up 4 px a second in the fill's
## light. [method set_still] (Reduce flashing) holds all of it still. Nothing moves while the hall is not visible
## (another menu screen shows), so it runs only on the main menu. The hall reads its inputs and changes nothing: it
## emits no signal and takes no input (mouse IGNORE). Scene: scenes/menu/menu_hall.tscn.

## The light pass on the tile layer.
const LIGHT_SHADER := preload("res://scripts/ui/menu/menu_hall_light.gdshader")
## The composition of UI_DESIGN 31.6, row by row: `#` wall, `T` a wall with a torch, `B` a wall with a banner, `.`
## floor (now and then its other drawing), `,` the other floor, `C` a column, `x` a broken one, `S` the statue, `>` the
## stairs over the halo, `c` a chest, `@` the hero, `p` and `q` the party, `b` `g` `r` a bat, a goblin and a rat.
const LAYOUT: PackedStringArray = [
	"##############################",
	"##############################",
	"##########T#B#T#B#T###########",
	"########.............#########",
	"########.C.........C.#########",
	"########.............#########",
	"####.......S.....S.......#####",
	"..............................",
	"..............>..........g....",
	".....b........@...............",
	"####.......S.p.q.S.......#####",
	"########..,..........#########",
	"########.C....,....x.#########",
	"########...c......r..#########",
	"############.....#############",
	"############.....#############",
	"############.....#############",
]
## Pixels per cell.
const CELL := 32
## The composition's cells across and down.
const COLUMNS := 30
const ROWS := 17
## Where the composition's top-left corner sits on the reference canvas (960×540).
const REFERENCE_ORIGIN := Vector2i(0, -2)
## The reference canvas height (the composition is centred vertically on others).
const REFERENCE_HEIGHT := 540
## The stairs' cell, and the x of its column's centre on the reference canvas.
const STAIRS_CELL := Vector2i(14, 8)
const REFERENCE_CENTRE := 464
## How far right of the gap's middle the stairs' column sits (464 against the middle of 308..552 at 960×540).
const GAP_SHIFT := 34
## Half the party's width (three cells): the stairs' column keeps this much of the gap on either side when it can.
const PARTY_HALF := 48
## The composition rows that run on as corridors past its sides, and the columns of the south exit that run on below.
const CORRIDOR_ROWS := Vector2i(7, 9)
const EXIT_COLUMNS := Vector2i(12, 16)
## The share (out of 100) of the `.` cells that take the biome's other floor.
const OTHER_FLOOR_SHARE := 8
## How many party members stand at the stairs at most, and where (`@` the hero, then `p`, `q`).
const PARTY_SHOWN := 2
const HERO_CELL := Vector2i(14, 9)
const MEMBER_CELLS: Array[Vector2i] = [Vector2i(13, 10), Vector2i(15, 10)]
## How visible the lurkers in the corridors are ("half-seen").
const LURKER_ALPHA := 0.6

## The DCSS drawings (UI_DESIGN 31.6).
const TORCH_PATHS: Array[String] = ["res://assets/dcss/dungeon/wall/torches/torch_2.png",
	"res://assets/dcss/dungeon/wall/torches/torch_3.png", "res://assets/dcss/dungeon/wall/torches/torch_4.png"]
const BANNER_PATH := "res://assets/dcss/dungeon/wall/banners/banner_1.png"
const HALO_PATH := "res://assets/dcss/misc/halo.png"
const COLUMN_LEFT_PATH := "res://assets/dcss/dungeon/statues/crumbled_column_1.png"
const COLUMN_RIGHT_PATH := "res://assets/dcss/dungeon/statues/crumbled_column_3.png"
const COLUMN_BROKEN_PATH := "res://assets/dcss/dungeon/statues/crumbled_column_6.png"
const CHEST_PATH := "res://assets/dcss/dungeon/chest_2_closed.png"
const LURKER_PATHS := {
	"b": "res://assets/dcss/monster/animals/bat.png",
	"g": "res://assets/dcss/monster/goblin_new.png",
	"r": "res://assets/dcss/monster/animals/rat.png",
}
const SHADOW_NORTH_PATH := "res://assets/dcss/dungeon/wall/shadow_north.png"
const SHADOW_WEST_PATH := "res://assets/dcss/dungeon/wall/shadow_west.png"
const SHADOW_EAST_PATH := "res://assets/dcss/dungeon/wall/shadow_east.png"
## The stairs when the biome has no drawing of its own (the daily's stairs template's).
const STAIRS_FALLBACK_PATH := "res://assets/dcss/dungeon/gateways/stone_stairs_down.png"
## The statue around the stairs: this one unless the biome is listed in [constant STATUES].
const STATUE_DEFAULT_PATH := "res://assets/dcss/dungeon/statues/statue_angel.png"
## UI_DESIGN 31.6's small table of statues by biome id (the Crypt's wraith, as on the mockups' second board).
const STATUES := {
	&"biome.crypt": "res://assets/dcss/dungeon/statues/statue_wraith.png",
	&"biome.orc": "res://assets/dcss/dungeon/statues/orcish_idol_new.png",
	&"biome.elf": "res://assets/dcss/dungeon/statues/statue_archer.png",
	&"biome.snake": "res://assets/dcss/dungeon/statues/statue_naga.png",
	&"biome.shoals": "res://assets/dcss/dungeon/statues/statue_mermaid.png",
	&"biome.lair": "res://assets/dcss/dungeon/statues/statue_hydra.png",
	&"biome.volcano": "res://assets/dcss/dungeon/statues/statue_dragon.png",
	&"biome.tomb": "res://assets/dcss/dungeon/statues/statue_ancient_hero.png",
	&"biome.dis": "res://assets/dcss/dungeon/statues/statue_iron.png",
	&"biome.gehenna": "res://assets/dcss/dungeon/statues/statue_demonic_bust.png",
	&"biome.pandemonium": "res://assets/dcss/dungeon/statues/statue_ancient_evil.png",
	&"biome.zot": "res://assets/dcss/dungeon/statues/statue_orb_guardian.png",
}

## The light of UI_DESIGN 31.6, in the reference canvas's pixels (moved with the composition on other canvases).
const AMBIENT := Color(0.11, 0.11, 0.17)
const TORCH_COLOUR := Color(1.0, 0.62, 0.32)
const TORCHES_AT: Array[Vector2] = [Vector2(336, 76), Vector2(464, 76), Vector2(592, 76)]
const TORCH_RADII: Array[float] = [200.0, 190.0, 200.0]
const TORCH_POWER: Array[float] = [1.7, 1.4, 1.7]
const TORCH_FALLOFF := 1.6
const FILL_AT := Vector2(464, 290)
const FILL_RADIUS := 330.0
const FILL_STRETCH := 1.25
const FILL_COLOUR := Color(0.95, 0.88, 0.8)
const FILL_POWER := 0.95
const FILL_FALLOFF := 1.15
const GLOW_AT := Vector2(464, 270)
const GLOW_RADIUS := 130.0
const GLOW_COLOUR := Color(0.62, 0.5, 1.0)
const GLOW_POWER := 1.6
const GLOW_FALLOFF := 2.0
## The light's 7 brightness bands run from 0 to this (UI_DESIGN 31.6 names 7 bands; the approved mockups' lit walls
## measure 1.5 times their drawing, so the bands are 0, 0.25 ... 1.5: the light brightens as well as darkens).
const BAND_TOP := 1.5
## The veil (UI_DESIGN 31.6): from this far to that far either side of the stairs' column, at most this dark.
const VEIL_NEAR := 130.0
const VEIL_FAR := 330.0
const VEIL_MAX := 0.6

## The motion (UI_DESIGN 31.6).
const TORCH_LEVELS: Array[float] = [0.9, 1.0, 1.08]
const FLICKER_MIN := 0.10
const FLICKER_MAX := 0.25
const BREATH := 0.12
const BREATH_PERIOD := 4.0
const MOTE_COUNT := 12
const MOTE_SPEED := 4.0
const MOTE_ALPHA := 0.25
## How far into the fill's light the motes drift (a share of its radius).
const MOTE_REACH := 0.6

var _tiles: Control
var _motes_layer: Control
var _material: ShaderMaterial
var _hero_doll: DollView
var _member_dolls: Array[DollView] = []

var _biome: BiomeDef = null
var _day_key: String = ""
var _day_shift := Vector2i.ZERO
var _hero: PlayerProfile = null
var _members: Array[Dictionary] = []
var _left := Rect2i()
var _right := Rect2i()
# The composition's top-left corner in the hall's pixels, and the stairs' column centre.
var _origin := Vector2i(REFERENCE_ORIGIN)
var _centre := REFERENCE_CENTRE
# What the tile layer draws: [Texture2D, Vector2, Color] in order, and each composition cell's drawings (tests).
var _draws: Array = []
var _cell_drawings: Dictionary = {}
var _stairs_rect := Rect2()

var _still: bool = false
var _rng := RandomNumberGenerator.new()
var _levels: Array[float] = [1.0, 1.0, 1.0]
var _flicker_left: Array[float] = [0.0, 0.0, 0.0]
var _breath_time: float = 0.0
var _glow: float = 1.0
var _motes: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Rule 3: presentation randomness on its own unseeded generator, never a run's stream.
	_rng.randomize()


func _ready() -> void:
	_bind()
	set_notify_transform(true)
	_rebuild()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_RESIZED:
			if _tiles != null:
				_rebuild()
		NOTIFICATION_TRANSFORM_CHANGED:
			if _material != null:
				_material.set_shader_parameter(&"hall_origin", global_position)


func _process(delta: float) -> void:
	if _still or _biome == null or not is_visible_in_tree():
		return
	for i: int in _levels.size():
		_flicker_left[i] -= delta
		if _flicker_left[i] <= 0.0:
			_levels[i] = TORCH_LEVELS[_rng.randi_range(0, TORCH_LEVELS.size() - 1)]
			_flicker_left[i] = _rng.randf_range(FLICKER_MIN, FLICKER_MAX)
	_breath_time = fmod(_breath_time + delta, BREATH_PERIOD)
	_glow = 1.0 + BREATH * sin(TAU * _breath_time / BREATH_PERIOD)
	_apply_light()
	_drift(delta)


## Dresses the hall for the day: [param biome] (today's daily's first floor, [method daily_biome]; null shows an empty
## hall) gives the walls, floors, stairs and tint; [param day_key] ("YYYY-MM-DD") picks each cell's drawing; [param
## hero] stands below the stairs with up to two of [param members] ([method party_of]'s dictionaries: "body", a
## Texture2D, and "layers", the Texture2Ds above it bottom first); without a hero nobody stands there.
func show_day(biome: BiomeDef, day_key: String, hero: PlayerProfile, members: Array[Dictionary]) -> void:
	_biome = biome
	_day_key = day_key
	_day_shift = day_shift(day_key)
	_hero = hero
	_members.clear()
	if hero != null:
		for member: Dictionary in members:
			if _members.size() >= PARTY_SHOWN:
				break
			_members.append(member)
	_rebuild()


## Holds the light still (Reduce flashing, SK13): no flicker, no breath, no dust; false lets it move again.
func set_still(still: bool) -> void:
	if _still == still:
		return
	_still = still
	_levels = [1.0, 1.0, 1.0]
	_glow = 1.0
	_breath_time = 0.0
	_motes.clear()
	if not still and _biome != null:
		_spawn_motes()
	_apply_light()
	if _motes_layer != null:
		_motes_layer.queue_redraw()


## Where the menu's two columns are, in the hall's coordinates: [param left] the button column, [param right] the
## cards. The stairs' column and so the whole composition, its light and its veil follow the gap between them.
func columns(left: Rect2i, right: Rect2i) -> void:
	if left == _left and right == _right:
		return
	_left = left
	_right = right
	_rebuild()


## The default biome of the first floor of the daily of [param day_seed] (DailySeed): the floor builder's step 3 read
## without building the floor (FloorBuilder.daily_biome: since step 2's ladder, floor 1's own biome among those
## covering its band, drawn after its layout). Null without a config.
static func daily_biome(game: GameConfig, day_seed: int) -> BiomeDef:
	return FloorBuilder.daily_biome(game, day_seed)


## Up to [constant PARTY_SHOWN] members of [param profile]'s last party (PlayerProfile.party_last, in slot order) still
## in its roster, as [method show_day]'s member dictionaries ("body" and "layers", as DollView.set_from_member shows
## the member; [param resolver]: DB.get_def). Empty without a profile.
static func party_of(profile: PlayerProfile, game: GameConfig, resolver: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if profile == null:
		return out
	for uid: String in profile.party_last:
		var member := profile.companion(uid)
		if member == null:
			continue
		var doll := DollView.new()
		doll.set_from_member(member, game, resolver)
		out.append({"body": doll.shown_body(), "layers": doll.shown_layers()})
		doll.free()
		if out.size() >= PARTY_SHOWN:
			break
	return out


## The statue drawn around the stairs for [param biome] (UI_DESIGN 31.6's table; the angel unless listed).
static func statue_path(biome: BiomeDef) -> String:
	if biome == null:
		return STATUE_DEFAULT_PATH
	return str(STATUES.get(biome.id, STATUE_DEFAULT_PATH))


## The composition's character at cell [param cell] (composition coordinates, any integers): the reference inside it,
## the corridor rows and the south exit running on past it, walls everywhere else.
static func layout_char(cell: Vector2i) -> String:
	if cell.x >= 0 and cell.x < COLUMNS and cell.y >= 0 and cell.y < ROWS:
		return LAYOUT[cell.y][cell.x]
	if cell.y >= CORRIDOR_ROWS.x and cell.y <= CORRIDOR_ROWS.y:
		return "."
	if cell.y >= ROWS and cell.x >= EXIT_COLUMNS.x and cell.x <= EXIT_COLUMNS.y:
		return "."
	return "#"


## The shift of the cells' hash for [param day_key]: a 32-bit FNV-1a of the key, split into two 16-bit halves (a pure
## function of the date, so the same day draws the same hall everywhere).
static func day_shift(day_key: String) -> Vector2i:
	var h := 2166136261
	for byte: int in day_key.to_utf8_buffer():
		h = ((h ^ byte) * 16777619) & 0xFFFFFFFF
	return Vector2i(h & 0xFFFF, (h >> 16) & 0xFFFF)


## The biome the hall is dressed as (null: empty).
func shown_biome() -> BiomeDef:
	return _biome


## The day key the drawings were picked for.
func shown_day_key() -> String:
	return _day_key


## The composition's top-left corner in the hall's pixels (REFERENCE_ORIGIN on the reference canvas).
func origin() -> Vector2i:
	return _origin


## The x of the stairs' column centre in the hall's pixels (464 on the reference canvas).
func centre_x() -> int:
	return _centre


## Where the stairs are drawn (an empty rect while the hall is empty).
func stairs_rect() -> Rect2:
	return _stairs_rect


## Each drawn cell's drawings, bottom first, by composition cell (tests: the same day draws the same hall).
func cell_drawings() -> Dictionary:
	return _cell_drawings


## The dolls standing at the stairs, the hero first (none without a hero).
func dolls() -> Array[DollView]:
	var out: Array[DollView] = []
	if _hero_doll != null and _hero_doll.visible:
		out.append(_hero_doll)
	for doll: DollView in _member_dolls:
		if doll.visible:
			out.append(doll)
	return out


## Whether the light is held still ([method set_still]).
func is_still() -> bool:
	return _still


## The torches' flicker levels (1.0 each while still).
func torch_levels() -> Array[float]:
	return _levels.duplicate()


## The stairs' glow's breath factor (1.0 while still).
func glow() -> float:
	return _glow


## The dust motes' positions in the hall's pixels (none while still).
func motes() -> PackedVector2Array:
	return _motes.duplicate()


## The light pass's material (tests read its parameters).
func light_material() -> ShaderMaterial:
	return _material


# --- Building ------------------------------------------------------------------------------------------------------


# Finds the scene's layers (or makes them when the script runs without its scene) and the dolls.
func _bind() -> void:
	if _tiles != null:
		return
	_tiles = get_node_or_null(^"%Tiles") as Control
	if _tiles == null:
		_tiles = _make_layer(&"Tiles")
	_motes_layer = get_node_or_null(^"%Motes") as Control
	if _motes_layer == null:
		_motes_layer = _make_layer(&"Motes")
	_material = ShaderMaterial.new()
	_material.shader = LIGHT_SHADER
	_tiles.material = _material
	_tiles.draw.connect(_draw_tiles)
	_motes_layer.draw.connect(_draw_motes)
	_hero_doll = _make_doll(&"Hero")
	for i: int in PARTY_SHOWN:
		_member_dolls.append(_make_doll(StringName("Member%d" % (i + 1))))


func _make_layer(layer_name: StringName) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


# A doll standing in the hall: lit by the tile layer's material, 1:1.
func _make_doll(doll_name: StringName) -> DollView:
	var doll := DollView.new()
	doll.name = doll_name
	doll.pixel_scale = 1
	doll.use_parent_material = true
	doll.visible = false
	_tiles.add_child(doll)
	return doll


# Places the composition for the canvas and the columns, lists the drawings, stands the party and sets the light.
func _rebuild() -> void:
	if _tiles == null:
		return
	_place()
	_draws.clear()
	_cell_drawings.clear()
	_stairs_rect = Rect2()
	if _biome != null and _biome.tiles != null:
		_list_drawings()
	_stand_party()
	_motes.clear()
	if not _still and _biome != null:
		_spawn_motes()
	_apply_light()
	_tiles.queue_redraw()
	_motes_layer.queue_redraw()


# The stairs' column centre from the gap between the columns, and the composition's corner.
func _place() -> void:
	var centre := REFERENCE_CENTRE + floori((size.x - 960.0) / 2.0)
	if _left.size.x > 0 and _right.size.x > 0 and _right.position.x > _left.end.x:
		var gap_left := _left.end.x
		var gap_right := _right.position.x
		@warning_ignore("integer_division")
		var middle := (gap_left + gap_right) / 2
		centre = middle
		if gap_right - gap_left >= 2 * PARTY_HALF:
			centre = clampi(middle + GAP_SHIFT, gap_left + PARTY_HALF, gap_right - PARTY_HALF)
	_centre = centre
	var shift_y := floori((size.y - REFERENCE_HEIGHT) / 2.0)
	_origin = Vector2i(REFERENCE_ORIGIN.x + centre - REFERENCE_CENTRE, REFERENCE_ORIGIN.y + shift_y)


# Every cell the canvas shows, in rows: its floor or wall, the floor's wall shadows, then what stands on it.
func _list_drawings() -> void:
	var tiles := _biome.tiles
	var floors := tiles.floor_textures
	var walls := tiles.walls_for(0)
	if floors.is_empty() or walls.is_empty():
		return
	# A biome that mixes two tile families (BiomeTiles.floor_main, wall_main: the Vaults) shows only its main family
	# here: the hall is one room of one stone, as the mockups drew it.
	var wall_family := tiles.wall_main if tiles.wall_set_size <= 0 and tiles.wall_main > 0 else walls.size()
	var floor_family := mini(tiles.floor_main, floors.size()) if tiles.floor_main > 0 else floors.size()
	var first := Vector2i(floori(-_origin.x / float(CELL)), floori(-_origin.y / float(CELL)))
	var last := Vector2i(floori((size.x - 1.0 - _origin.x) / CELL), floori((size.y - 1.0 - _origin.y) / CELL))
	var statue := load(statue_path(_biome)) as Texture2D
	var stairs := _biome.stairs_texture if _biome.stairs_texture != null else load(STAIRS_FALLBACK_PATH) as Texture2D
	for cy: int in range(first.y, last.y + 1):
		for cx: int in range(first.x, last.x + 1):
			var cell := Vector2i(cx, cy)
			var at := Vector2(_origin + cell * CELL)
			var mark := layout_char(cell)
			var mixed := TerrainView.cell_hash(cell + _day_shift)
			var drawn: Array[Texture2D] = []
			if _is_wall(mark):
				drawn.append(walls[TerrainView.variant_index(cell + _day_shift, mini(wall_family, walls.size()))])
				if mark == "T":
					drawn.append(load(TORCH_PATHS[mixed % TORCH_PATHS.size()]) as Texture2D)
				elif mark == "B":
					drawn.append(load(BANNER_PATH) as Texture2D)
			else:
				drawn.append(floors[_floor_index(mark, mixed, floor_family)])
				if _is_wall(layout_char(cell + Vector2i.UP)):
					drawn.append(load(SHADOW_NORTH_PATH) as Texture2D)
				if _is_wall(layout_char(cell + Vector2i.LEFT)):
					drawn.append(load(SHADOW_WEST_PATH) as Texture2D)
				if _is_wall(layout_char(cell + Vector2i.RIGHT)):
					drawn.append(load(SHADOW_EAST_PATH) as Texture2D)
				match mark:
					"C":
						drawn.append(load(COLUMN_LEFT_PATH if cx < STAIRS_CELL.x else COLUMN_RIGHT_PATH) as Texture2D)
					"x":
						drawn.append(load(COLUMN_BROKEN_PATH) as Texture2D)
					"S":
						drawn.append(statue)
					">":
						drawn.append(load(HALO_PATH) as Texture2D)
						drawn.append(stairs)
						_stairs_rect = Rect2(at, Vector2(CELL, CELL))
					"c":
						drawn.append(load(CHEST_PATH) as Texture2D)
			for texture: Texture2D in drawn:
				if texture != null:
					_draws.append([texture, at, Color.WHITE])
			if LURKER_PATHS.has(mark):
				var lurker := load(str(LURKER_PATHS[mark])) as Texture2D
				_draws.append([lurker, at, Color(1.0, 1.0, 1.0, LURKER_ALPHA)])
				drawn.append(lurker)
			_cell_drawings[cell] = drawn


# The floor drawing of a cell marked [param mark]: the main one, or one of the others for `,` and for
# OTHER_FLOOR_SHARE % of the `.` cells (by the cell's hash [param mixed]).
static func _floor_index(mark: String, mixed: int, count: int) -> int:
	if count <= 1:
		return 0
	if mark != "," and mixed % 100 >= OTHER_FLOOR_SHARE:
		return 0
	@warning_ignore("integer_division")
	return 1 + (mixed / 100) % (count - 1)


static func _is_wall(mark: String) -> bool:
	return mark == "#" or mark == "T" or mark == "B"


# The hero at the stairs and up to two members beside them (nobody without a hero or an empty hall).
func _stand_party() -> void:
	var standing := _hero != null and _biome != null
	_hero_doll.visible = standing
	if standing:
		_hero_doll.set_from_profile(_hero, DB.config, DB.get_def)
		_place_doll(_hero_doll, HERO_CELL)
	for i: int in _member_dolls.size():
		var doll := _member_dolls[i]
		doll.visible = standing and i < _members.size()
		if not doll.visible:
			continue
		var member := _members[i]
		var layers: Array[Texture2D] = []
		layers.assign(member.get("layers", []))
		doll.set_doll(member.get("body") as Texture2D, layers)
		_place_doll(doll, MEMBER_CELLS[i])


func _place_doll(doll: DollView, cell: Vector2i) -> void:
	doll.position = Vector2(_origin + cell * CELL)
	doll.size = Vector2(CELL, CELL)


# --- The light and the motion --------------------------------------------------------------------------------------


# Sends the light of UI_DESIGN 31.6, moved with the composition, with the torches' levels and the glow's breath.
func _apply_light() -> void:
	if _material == null:
		return
	var tint := _biome.ambient_tint if _biome != null else Color.WHITE
	var shift := Vector2(_origin - REFERENCE_ORIGIN)
	var shapes := PackedVector4Array()
	var tints := PackedVector4Array()
	for i: int in TORCHES_AT.size():
		var at := TORCHES_AT[i] + shift
		shapes.append(Vector4(at.x, at.y, TORCH_RADII[i], TORCH_FALLOFF))
		var power := TORCH_POWER[i] * _levels[i]
		tints.append(Vector4(TORCH_COLOUR.r * power, TORCH_COLOUR.g * power, TORCH_COLOUR.b * power, 1.0))
	var fill := FILL_AT + shift
	shapes.append(Vector4(fill.x, fill.y, FILL_RADIUS, FILL_FALLOFF))
	var fill_colour := FILL_COLOUR * tint
	tints.append(Vector4(fill_colour.r * FILL_POWER, fill_colour.g * FILL_POWER, fill_colour.b * FILL_POWER,
			FILL_STRETCH))
	var glow_at := GLOW_AT + shift
	shapes.append(Vector4(glow_at.x, glow_at.y, GLOW_RADIUS, GLOW_FALLOFF))
	var glow_power := GLOW_POWER * _glow
	tints.append(Vector4(GLOW_COLOUR.r * glow_power, GLOW_COLOUR.g * glow_power, GLOW_COLOUR.b * glow_power, 1.0))
	var ambient := AMBIENT * tint
	_material.set_shader_parameter(&"hall_origin", global_position if is_inside_tree() else Vector2.ZERO)
	_material.set_shader_parameter(&"ambient", Vector3(ambient.r, ambient.g, ambient.b))
	_material.set_shader_parameter(&"band_top", BAND_TOP)
	_material.set_shader_parameter(&"light_shape", shapes)
	_material.set_shader_parameter(&"light_tint", tints)
	_material.set_shader_parameter(&"veil_x", float(_centre))
	_material.set_shader_parameter(&"veil_near", VEIL_NEAR)
	_material.set_shader_parameter(&"veil_far", VEIL_FAR)
	_material.set_shader_parameter(&"veil_max", VEIL_MAX)
	_material.set_shader_parameter(&"veil_color", Vector3(UiPalette.VOID.r, UiPalette.VOID.g, UiPalette.VOID.b))


# The fill's light the motes drift in, as its centre and its (unstretched) radius.
func _mote_field() -> Rect2:
	var at := FILL_AT + Vector2(_origin - REFERENCE_ORIGIN)
	var reach := FILL_RADIUS * MOTE_REACH
	return Rect2(at, Vector2(reach, reach / FILL_STRETCH))


func _spawn_motes() -> void:
	_motes.clear()
	for i: int in MOTE_COUNT:
		_motes.append(_mote_spot())


# A spot inside the motes' field (an ellipse: the fill's light is flattened).
func _mote_spot() -> Vector2:
	var field := _mote_field()
	var angle := _rng.randf() * TAU
	var reach := sqrt(_rng.randf())
	return field.position + Vector2(cos(angle) * field.size.x, sin(angle) * field.size.y) * reach


func _in_field(spot: Vector2) -> bool:
	var field := _mote_field()
	var d := (spot - field.position) / field.size
	return d.length_squared() <= 1.0


# The motes rise; one that leaves the light starts again somewhere in it. Redrawn when a mote changed pixel.
func _drift(delta: float) -> void:
	var moved := false
	for i: int in _motes.size():
		var before := _motes[i].floor()
		var spot := _motes[i] + Vector2(0.0, -MOTE_SPEED * delta)
		if not _in_field(spot):
			spot = _mote_spot()
		_motes[i] = spot
		moved = moved or spot.floor() != before
	if moved:
		_motes_layer.queue_redraw()


func _draw_tiles() -> void:
	for entry: Array in _draws:
		_tiles.draw_texture(entry[0] as Texture2D, entry[1] as Vector2, entry[2] as Color)


func _draw_motes() -> void:
	var colour := Color(UiPalette.TEXT, MOTE_ALPHA)
	for spot: Vector2 in _motes:
		_motes_layer.draw_rect(Rect2(spot.floor(), Vector2.ONE), colour)
