extends SceneTree
## Draws the hero's skill icons (DECISIONS SI; the user's choice of 2026-11-11, the "School Plate" style). Each icon is
## the skill's 26×26 symbol, `assets/icons/skills/symbols/<skill file>.png` (PixelLab art, one per skill), set on a
## 32×32 plate tinted by the skill's school. The plate is drawn here, never by the AI, so every icon of the set gets the
## identical frame, and a new skin redraws the whole set in one run. Run it after adding or replacing a symbol, then
## import:
##
##     bash tools/dev/godot_locked.sh --headless --path "$P" --script res://tools/content/skill_icons.gd
##
## With `-- --check` it writes nothing and fails when an icon is missing or differs from its symbol on its plate.
## The symbols folder holds a `.gdignore`: the symbols are source art the game never loads.

## The source symbols, one PNG per skill file stem (`skill_fireball.png`).
const SYMBOLS := "res://assets/icons/skills/symbols/"
## The finished icons the skills wear, by the same stem.
const ICONS := "res://assets/icons/skills/"
## The skill definitions the stems name.
const SKILLS := "res://data/skills/"
## The icon's side: a cell of the game's 32 px grid.
const SIZE := 32
## The symbol's side: the plate's 28 px well less a pixel of air all round.
const SYMBOL_SIZE := 26
## Where the symbol sits on the plate.
const SYMBOL_AT := Vector2i(3, 3)
## The stepped glow behind the symbol: its radii from the well's centre, widest first (SI1).
const GLOW_RADII: Array[float] = [13.0, 9.0, 5.0]
## The tint's share of the well's colour inside each of [constant GLOW_RADII].
const GLOW_SHARES: Array[float] = [0.10, 0.18, 0.27]

## The plate tints by key (SI2): the element colours where a school deals one, a brown for earth, a magenta for the
## arcane schools and a steel grey for techniques.
const TINTS := {
	&"fire": Color8(0xFF, 0x80, 0x1A), &"cold": Color8(0x80, 0xCC, 0xFF), &"lightning": Color8(0xFF, 0xEB, 0x59),
	&"earth": Color8(0xC4, 0x9A, 0x62), &"poison": Color8(0x73, 0xD9, 0x4D), &"shadow": Color8(0x8C, 0x66, 0xCC),
	&"arcane": Color8(0xD2, 0x7D, 0xFF), &"holy": Color8(0xFF, 0xE9, 0xA0), &"martial": Color8(0xC8, 0xC2, 0xB8),
}
## A school's plate (SkillDef.school).
const SCHOOL_PLATES := {
	"Fire": &"fire", "Ice": &"cold", "Air": &"lightning", "Earth": &"earth", "Poison": &"poison",
	"Necromancy": &"shadow", "Holy": &"holy", "Translocation": &"arcane", "Conjuration": &"arcane",
	"Enchantment": &"arcane", "Transmutation": &"arcane", "Divination": &"arcane",
}
## The plate of a skill without a school that deals an element (Fireball, Frost Bolt).
const ELEMENT_PLATES := {
	&"element.fire": &"fire", &"element.cold": &"cold", &"element.lightning": &"lightning",
	&"element.poison": &"poison", &"element.shadow": &"shadow", &"element.holy": &"holy",
}
## The skills with neither a school nor a telling element, by id. Addition (DECISIONS MS10): the guild members'
## borrowed enemy skills that need one, Mend Ally (holy), Blink (the translocations' magenta) and Venom Sting (poison:
## marked basic, it would otherwise wear steel).
const PLATE_OF := {
	&"skill.bless": &"holy", &"skill.heal": &"holy", &"skill.potionheal": &"holy", &"skill.purify": &"holy",
	&"skill.sanctuary": &"holy", &"skill.vanish": &"shadow", &"skill.e.healally": &"holy", &"skill.e.blink": &"arcane",
	&"skill.e.sting": &"poison",
}


func _init() -> void:
	var check := "--check" in OS.get_cmdline_user_args()
	var problems := PackedStringArray()
	var done := 0
	for stem: String in symbol_stems():
		var icon := icon_of(stem, problems)
		if icon == null:
			continue
		var path := ProjectSettings.globalize_path(ICONS + stem + ".png")
		if check:
			var have := Image.load_from_file(path)
			if have == null or not _same(have, icon):
				problems.append("%s: %s.png is missing or stale" % [stem, stem])
			continue
		if icon.save_png(path) != OK:
			problems.append("%s: could not write %s.png" % [stem, stem])
			continue
		done += 1
	for problem: String in problems:
		printerr(problem)
	print("SKILL ICONS %s %d" % ["FAIL" if not problems.is_empty() else "OK", done])
	quit(1 if not problems.is_empty() else 0)


## The stems of every symbol, sorted.
static func symbol_stems() -> PackedStringArray:
	var stems := PackedStringArray()
	for file: String in DirAccess.get_files_at(SYMBOLS):
		if file.ends_with(".png"):
			stems.append(file.get_basename())
	stems.sort()
	return stems


## The finished icon of the skill file [param stem]: its symbol on its plate; null and a problem when the skill or its
## symbol is missing or the symbol is not 26×26.
static func icon_of(stem: String, problems: PackedStringArray) -> Image:
	var skill := ResourceLoader.load(SKILLS + stem + ".tres") as SkillDef
	if skill == null:
		problems.append("%s: no skill at %s%s.tres" % [stem, SKILLS, stem])
		return null
	var symbol := Image.load_from_file(ProjectSettings.globalize_path(SYMBOLS + stem + ".png"))
	if symbol == null or symbol.get_width() != SYMBOL_SIZE or symbol.get_height() != SYMBOL_SIZE:
		problems.append("%s: the symbol must be %d×%d" % [stem, SYMBOL_SIZE, SYMBOL_SIZE])
		return null
	symbol.convert(Image.FORMAT_RGBA8)
	var icon := plate(TINTS[plate_of(skill)])
	icon.blend_rect(symbol, Rect2i(Vector2i.ZERO, symbol.get_size()), SYMBOL_AT)
	return icon


## The plate key of [param skill] (SI2): its override, else its school's, else steel for a technique or a basic
## attack, else its first damage element's, else steel.
static func plate_of(skill: SkillDef) -> StringName:
	if PLATE_OF.has(skill.id):
		return PLATE_OF[skill.id]
	if SCHOOL_PLATES.has(skill.school):
		return SCHOOL_PLATES[skill.school]
	if skill.technique or skill.is_basic:
		return &"martial"
	for effect: SkillEffect in skill.effects:
		var damage := effect as DealDamageEffect
		if damage != null and damage.element != null and ELEMENT_PLATES.has(damage.element.id):
			return ELEMENT_PLATES[damage.element.id]
	return &"martial"


## The empty plate in [param tint]: a 30×30 tile a pixel in from the edge, its bevel lit from the top left, its well
## the tint at 12 % with the stepped glow (SI1).
static func plate(tint: Color) -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var base := _mix(tint, Color.BLACK, 0.88)
	var centre := Vector2(15.5, 15.5)
	for y in range(2, SIZE - 2):
		for x in range(2, SIZE - 2):
			var reach := Vector2(x, y).distance_to(centre)
			var colour := base
			for i in GLOW_RADII.size():
				if reach <= GLOW_RADII[i]:
					colour = _mix(base, tint, GLOW_SHARES[i])
			img.set_pixel(x, y, colour)
	var lit := _mix(tint, Color.WHITE, 0.25)
	var shade := _mix(tint, Color.BLACK, 0.6)
	for i in range(1, SIZE - 1):
		img.set_pixel(i, 1, lit)
		img.set_pixel(1, i, lit)
		img.set_pixel(i, SIZE - 2, shade)
		img.set_pixel(SIZE - 2, i, shade)
	var corner := _mix(tint, Color.BLACK, 0.25)
	img.set_pixel(SIZE - 2, 1, corner)
	img.set_pixel(1, SIZE - 2, corner)
	return img


## [param a] moved [param share] of the way to [param b], on whole 8-bit channels so the plate is exact.
static func _mix(a: Color, b: Color, share: float) -> Color:
	return Color8(roundi(a.r8 + (b.r8 - a.r8) * share), roundi(a.g8 + (b.g8 - a.g8) * share),
			roundi(a.b8 + (b.b8 - a.b8) * share))


static func _same(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	return a.get_data() == b.get_data()
