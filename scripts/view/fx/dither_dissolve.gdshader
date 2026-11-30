// The dithered dissolve of an entity view (milestone 20 step 3; DECISIONS JU9, JU13; ARCHITECTURE §39.4; UI_DESIGN
// 32.4): a vanishing death's 0.30 s after its kill flash, and the hero going down the stairs. The sprite's pixels go
// in the order of the 4×4 Bayer matrix (the menu hall's pattern, UI_DESIGN 31.6), measured in the drawing's own texels
// (drawn 1:1, so they are canvas pixels at every UI scale), and the next two levels to go show the `void` edge colour
// first, so the body crumbles into the dark instead of fading. EntityView swaps it onto its look node (the Body sprite
// or the PaperDoll) for the dissolve only; flash_white stays its everyday material. GL Compatibility; shaders compile
// only in windowed runs (check it with a windowed screenshot run).
shader_type canvas_item;

// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// How far the dissolve is: 0 whole, 1 gone.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// The colour of the pixels about to go (the `void` token).
uniform vec4 edge_color : source_color = vec4(0.047, 0.043, 0.063, 1.0);
// How many Bayer levels ahead of the dissolve show the edge colour (2 of 16).
uniform float edge_width = 0.125;
// BE: the Bayer cell in texels (2: one DD texel of the 128-px art, two physical pixels at UI factor ×2).
uniform float block = 2.0;

// The Bayer threshold of a texel, in (0, 1).
float threshold(vec2 texel) {
	vec2 cell = floor(texel / max(block, 1.0));
	int x = int(mod(cell.x, 4.0));
	int y = int(mod(cell.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	vec4 base = COLOR;
	vec2 texel = floor(UV / TEXTURE_PIXEL_SIZE);
	float th = threshold(texel);
	if (progress >= th) {
		base.a = 0.0;
	} else if (progress > 0.0 && progress + edge_width >= th) {
		base.rgb = edge_color.rgb;
	}
	COLOR = base;
}
