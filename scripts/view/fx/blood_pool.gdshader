// A corpse's pool spreading (milestone 21 step 4; DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5): BloodView draws a
// spreading splatter through this shader until it is whole, then as an ordinary decal. Its pixels appear in the order
// of the 4×4 Bayer matrix (the menu hall's pattern, UI_DESIGN 31.6), earlier near the drawing's middle than at its
// edge, so the pool grows out of the body instead of fading in. Measured in the drawing's own texels (drawn 1:1, so they
// are canvas pixels at every UI scale); every pixel is the drawing's own or clear, never blended. Not unshaded: the
// biome tint and the light pass reach it as they reach the decal it becomes. GL Compatibility; shaders compile only in
// windowed runs (check it with a windowed screenshot run).
shader_type canvas_item;

// The 4×4 Bayer matrix (UI_DESIGN 31.6), row by row.
const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

// How far the pool has spread: 0 nothing, 1 whole.
uniform float amount : hint_range(0.0, 1.0) = 1.0;
// How much the distance from the middle delays a pixel (0: an even dither everywhere).
uniform float spread = 1.0;

// The Bayer threshold of a texel, in (0, 1).
float threshold(vec2 texel) {
	int x = int(mod(texel.x, 4.0));
	int y = int(mod(texel.y, 4.0));
	return (BAYER[y * 4 + x] + 0.5) / 16.0;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV * size);
	float reach = max(min(size.x, size.y) * 0.5, 1.0);
	float d = clamp(length(texel + vec2(0.5) - size * 0.5) / reach, 0.0, 1.0);
	float coverage = amount * (1.0 + spread) - spread * d;
	if (amount >= 1.0) {
		coverage = 1.0;
	}
	if (coverage <= threshold(texel)) {
		COLOR.a = 0.0;
	}
}
