// The screen effects over the map (milestone 20 step 3; DECISIONS JU9; ARCHITECTURE §39.4; UI_DESIGN 32.4): the
// low-health vignette, red edges `vignette_depth` canvas pixels deep that breathe with the heartbeat, and the hero's
// damage band, `band_depth` pixels of `danger` on the edges a hit came from. Both are opaque pixels thinned by the 4×4
// Bayer matrix (the menu hall's pattern, UI_DESIGN 31.6), never blended gradients, measured in canvas pixels of
// ScreenFx's rect (its VERTEX, not FRAGCOORD), so the dither stays pixel art at every UI scale.
// Addition (milestone 20 step 5; DECISIONS JU13; UI_DESIGN 32.7 "vignette"): the map's edge shade, `void` laid over the
// edges at most `shade` (12 % at the Full light) and fading to nothing `shade_depth` pixels in, in steps of
// `shade_step` dithered by the same Bayer matrix (so the darkening is flat inside a step and the steps meet in dots).
// The band and the low-health vignette draw over it. GL Compatibility; shaders compile only in windowed runs (check it
// with a windowed screenshot run).
shader_type canvas_item;
render_mode unshaded;

// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// The rect's size in canvas pixels (the map area).
uniform vec2 rect_size = vec2(720.0, 540.0);
// The colour of both effects (the `danger` token).
uniform vec4 tint : source_color = vec4(0.886, 0.333, 0.267, 1.0);
// How strongly the vignette shows (0 none; 1 the edge pixel always drawn); its depth and its pixels' opacity.
uniform float vignette = 0.0;
uniform float vignette_depth = 24.0;
uniform float vignette_alpha = 0.5;
// How strongly the band shows (0 none), its depth and its pixels' opacity.
uniform float band = 0.0;
uniform float band_depth = 3.0;
uniform float band_alpha = 0.85;
// The edges the band is drawn on: left, top, right, bottom (1 = on).
uniform vec4 band_edges = vec4(0.0);
// The map's edge shade: its strongest darkening at the edge (0 none), how deep it reaches, its steps, its colour.
uniform float shade = 0.0;
uniform float shade_depth = 64.0;
uniform float shade_step = 0.04;
uniform vec4 shade_color : source_color = vec4(0.047, 0.043, 0.063, 1.0);

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

// The Bayer threshold of a canvas pixel, in (0, 1).
float threshold(vec2 pixel) {
	int x = int(mod(pixel.x, 4.0));
	int y = int(mod(pixel.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	vec2 pixel = floor(local_pos);
	float th = threshold(pixel);
	float left = pixel.x;
	float top = pixel.y;
	float right = rect_size.x - 1.0 - pixel.x;
	float bottom = rect_size.y - 1.0 - pixel.y;
	float alpha = 0.0;
	vec3 rgb = tint.rgb;
	if (shade > 0.0) {
		float edge = min(min(left, right), min(top, bottom));
		if (edge < shade_depth) {
			float k = 1.0 - edge / max(shade_depth, 1.0);
			float dark = shade * k * k;
			float steps = floor(dark / max(shade_step, 0.001) + th);
			alpha = steps * shade_step;
			rgb = shade_color.rgb;
		}
	}
	if (vignette > 0.0) {
		float edge = min(min(left, right), min(top, bottom));
		if (edge < vignette_depth) {
			float density = vignette * (1.0 - edge / max(vignette_depth, 1.0));
			if (density > th) {
				alpha = vignette_alpha;
				rgb = tint.rgb;
			}
		}
	}
	if (band > 0.0) {
		float d = 100000.0;
		if (band_edges.x > 0.5) {
			d = min(d, left);
		}
		if (band_edges.y > 0.5) {
			d = min(d, top);
		}
		if (band_edges.z > 0.5) {
			d = min(d, right);
		}
		if (band_edges.w > 0.5) {
			d = min(d, bottom);
		}
		if (d < band_depth) {
			// The outermost row is the densest, the innermost half as dense.
			float density = band * (1.0 - 0.5 * d / max(band_depth, 1.0));
			if (density > th) {
				alpha = max(alpha, band_alpha);
				rgb = tint.rgb;
			}
		}
	}
	COLOR = vec4(rgb, alpha);
}
