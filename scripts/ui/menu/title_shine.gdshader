// The title's shine (phase C5; GDD §17.6 "Title", §16.12 "Main Menu"): DD's logo shine (rarity_glint.gdshader, the
// same diagonal line of light sweeping left to right every 8 s) for a title drawn as text instead of a picture. The
// rarity glint measures texels of the drawing's own texture, which for text are the font atlas's; this one measures
// the title control's local canvas pixels (VERTEX before the canvas transform), so the line crosses the whole word.
// MenuTitle drives [code]sweep[/code] (UiMotion.sweep_at: 0 to 1 across, -1 between sweeps) and draws its letters
// without a per-letter transform while the shine runs. GL Compatibility; shaders compile only in windowed runs.
shader_type canvas_item;

// How far the sweep has crossed the title (0 to 1); below 0 nothing is drawn.
uniform float sweep = -1.0;
// The line's width in canvas pixels.
uniform float width = 6.0;
// How much of the glint's colour replaces a lit pixel's.
uniform float strength = 0.7;
uniform vec4 glint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// The title's size in canvas pixels.
uniform vec2 extent = vec2(100.0, 40.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 base = COLOR;
	if (sweep >= 0.0 && base.a > 0.5) {
		vec2 texel = floor(local_pos);
		// The diagonal through a canvas pixel: its column plus its height from the bottom row.
		float diagonal = texel.x + (extent.y - 1.0 - texel.y);
		float front = mix(-width, extent.x + extent.y + width, sweep);
		if (diagonal >= front - width && diagonal < front) {
			base.rgb = mix(base.rgb, glint_color.rgb, strength);
		}
	}
	COLOR = base;
}
