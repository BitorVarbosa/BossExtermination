class_name RarityPalette
extends Resource
## The single source of rarity colours, so slot frames, tooltips and the map never drift apart (items spec §2.6).
## The defaults are Unity's palette (content spec §4.17).

## One colour per [enum Enums.Rarity], indexed by its value.
@export var colors: Array[Color] = [
	Color(0.7, 0.7, 0.7),
	Color(0.3, 0.8, 0.3),
	Color(0.3, 0.55, 0.95),
	Color(0.7, 0.35, 0.9),
	Color(1.0, 0.6, 0.1),
]


## Proposed: the colour of rarity [param r]; an undefined rarity falls back to the first (Common) colour, as in
## Unity, and to white when the palette is empty.
func color_for(r: int) -> Color:
	if r >= 0 and r < colors.size():
		return colors[r]
	if not colors.is_empty():
		return colors[0]
	return Color.WHITE
