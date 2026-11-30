// The shine over a won bout's VICTORY (milestone 21 step 5; DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6): the
// main menu logo's shine (rarity_glint.gdshader: a diagonal line of light sweeping once across a drawing, on its opaque
// pixels only) for a Label's text. A label draws its letters as glyph quads cut from the font's atlas, so the line is
// measured in the label's own pixels (its vertices' local position) across the text's span ([origin, origin + area]),
// not in a texture's texels. The font is a pixel font without anti-aliasing, so a letter's pixels are opaque or not.
// The letters are pale (the title's text colour), so a white line would not show on them: the band is gold, with a
// white leading edge, and lights only the letters' light pixels (their dark outline stays), as a glint on metal.
// The sweep is driven from script (FloorBanner.shine_victory: 0 to 1 across, -1 for none), so Reduce flashing drops it.
// GL Compatibility; shaders compile only in windowed runs (check it with a windowed screenshot run).
shader_type canvas_item;

// How far the sweep has crossed the text (0 to 1); below 0 nothing is drawn.
uniform float sweep = -1.0;
// The band's width in pixels.
uniform float width = 4.0;
// How much of the band's colour replaces a lit pixel's.
uniform float strength = 0.85;
uniform vec4 glint_color : source_color = vec4(1.0, 0.886, 0.478, 1.0);
// The leading edge's colour (one pixel of the band, at full strength).
uniform vec4 edge_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Pixels darker than this (the letters' outline) are left alone.
uniform float min_light = 0.35;
// The text's top-left corner and its size, in the label's pixels.
uniform vec2 origin = vec2(0.0);
uniform vec2 area = vec2(64.0, 16.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec4 base = COLOR;
	float light = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	if (sweep >= 0.0 && base.a > 0.5 && light > min_light) {
		vec2 pixel = floor(local_pos - origin);
		// The diagonal through a pixel: its column plus its height from the text's bottom row.
		float diagonal = pixel.x + (area.y - 1.0 - pixel.y);
		float front = mix(-width, area.x + area.y + width, sweep);
		if (diagonal >= front - 1.0 && diagonal < front) {
			base.rgb = edge_color.rgb;
		} else if (diagonal >= front - width && diagonal < front) {
			base.rgb = mix(base.rgb, glint_color.rgb, strength);
		}
	}
	COLOR = base;
}
