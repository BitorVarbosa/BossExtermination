// The dithered screen wipe (milestone 20 step 5; DECISIONS JU13; ARCHITECTURE §39.6; UI_DESIGN 32.6 "Floor and scene
// changes", 32.7): the floor change's curtain (DungeonView's %Curtain) and App's scene fades draw their void through
// it instead of a plain alpha fade, with the same durations and the same tweens. The rect's own alpha (its modulate,
// which the tweens already drive) is the wipe's amount: at 0 nothing is drawn, at 1 every pixel is void. In between,
// the void's pixels come in the order of the 4×4 Bayer matrix (the menu hall's pattern, UI_DESIGN 31.6), earlier near
// the origin (the hero's cell, or the centre) than far from it, so dots grow out of the origin and fill the screen;
// with `reveal`, the void leaves the origin first, so the new picture opens from it. Every pixel is opaque or clear
// (no blending), measured in canvas pixels of the rect (VERTEX, never FRAGCOORD), so the dither stays pixel art at
// every UI scale. GL Compatibility; shaders compile only in windowed runs (check it with a windowed screenshot run).
// Addition (milestone 21 step 2; DECISIONS MJ7; UI_DESIGN 33.3 "The map"): with `mask` the wipe masks a drawing instead
// of drawing the void (the map overlay's unroll from the hero's cell): a pixel keeps its own colour and alpha where the
// wipe has reached it and is clear elsewhere, the wipe's amount read from `amount` (the drawing's alpha is its own).
shader_type canvas_item;
render_mode unshaded;

// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// The rect's size in canvas pixels.
uniform vec2 rect_size = vec2(960.0, 540.0);
// Where the wipe starts, in the rect's canvas pixels (a negative x: the rect's centre).
uniform vec2 origin = vec2(-1.0, -1.0);
// How much the distance from the origin delays a pixel (0: an even dither everywhere).
uniform float spread = 1.0;
// False: the void grows out of the origin (a fade out); true: it leaves the origin first (a fade in).
uniform bool reveal = false;
// Milestone 21: mask a drawing (keep what the wipe reached) instead of drawing the void; the wipe's amount, 0 to 1;
// how far from the origin the wipe ends, in pixels (0: the rect's farthest corner; the map: its farthest explored cell).
uniform bool mask = false;
uniform float amount = 1.0;
uniform float radius = 0.0;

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
	float wipe = mask ? amount : COLOR.a;
	vec2 pixel = floor(local_pos);
	vec2 start = origin.x < 0.0 ? rect_size * 0.5 : origin;
	vec2 far = max(start, rect_size - start);
	float reach = radius > 0.0 ? radius : max(length(far), 1.0);
	float d = clamp(length(pixel + vec2(0.5) - start) / reach, 0.0, 1.0);
	float delay = reveal ? 1.0 - d : d;
	float coverage = wipe * (1.0 + spread) - spread * delay;
	if (wipe >= 1.0) {
		coverage = 1.0;
	}
	bool reached = coverage > threshold(pixel);
	if (mask) {
		COLOR = vec4(COLOR.rgb, reached ? COLOR.a : 0.0);
	} else {
		COLOR = vec4(COLOR.rgb, reached ? 1.0 : 0.0);
	}
}
