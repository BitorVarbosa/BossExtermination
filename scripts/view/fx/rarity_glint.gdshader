// The rarity glint (milestone 20 step 5; DECISIONS JU13; ARCHITECTURE §39.6; UI_DESIGN 32.7 "rarity_glint", 32.6
// "Logo"): a diagonal line of light sweeping once across a drawing, on its opaque pixels only. Rare and better item
// icons in slots (SlotView) glint every 3 s, Legendary ones every 1.5 s, 1 px wide; the main menu's logo shines the
// same way every 8 s, wider. The sweep is driven from script (UiMotion.sweep_at: 0 to 1 across, -1 between sweeps), so
// Reduce flashing and the screenshot tool can hold it still. Measured in the drawing's own texels (drawn 1:1, so they
// are canvas pixels at every UI scale); the line runs top-left to bottom-right and travels left to right.
// GL Compatibility; shaders compile only in windowed runs (check it with a windowed screenshot run).
shader_type canvas_item;

// How far the sweep has crossed the drawing (0 to 1); below 0 nothing is drawn.
uniform float sweep = -1.0;
// The line's width in texels.
uniform float width = 1.0;
// How much of the glint's colour replaces a lit pixel's.
uniform float strength = 0.7;
uniform vec4 glint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 base = COLOR;
	if (sweep >= 0.0 && base.a > 0.5) {
		vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
		vec2 texel = floor(UV * size);
		// The diagonal through a texel: its column plus its height from the bottom row.
		float diagonal = texel.x + (size.y - 1.0 - texel.y);
		float front = mix(-width, size.x + size.y + width, sweep);
		if (diagonal >= front - width && diagonal < front) {
			base.rgb = mix(base.rgb, glint_color.rgb, strength);
		}
	}
	COLOR = base;
}
