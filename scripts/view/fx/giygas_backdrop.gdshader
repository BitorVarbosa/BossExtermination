// The Unspeakable's floor (roadmap milestone 24; DECISIONS TB4; UI_DESIGN 36.2): an original backdrop in the spirit of a
// 16-bit RPG's psychic battle background, as the user asked ("similar to Giygas from EarthBound"): a slow crimson vortex
// whose arms twist inwards, a dark heart, a breathing pulse, and the interlaced wobble of those backgrounds (odd and even
// lines sway in opposite directions). Screen-space (SCREEN_UV), so the layer behind the map, the fog's unexplored cells
// and the faint veil over the floor all show one continuous pattern; quantised to blocks of [pixel] screen pixels and to
// a few colour steps, so it sits with the pixel art. Presentation only (BossBackdrop).
shader_type canvas_item;
render_mode unshaded;

// The pattern's opacity: 1 behind the map and on the void, about 0.12 for the veil over the floor.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// True on the fog's void: the drawn colour's alpha (its cross-fade as cells are explored) is kept.
uniform bool keep_alpha = false;
// Screen pixels per backdrop pixel.
uniform float pixel = 2.0;
// The animation's speed (1: the designed pace).
uniform float speed = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 fc = floor(FRAGCOORD.xy / pixel) * pixel;
	vec2 uv = (fc - 0.5 * res) / res.y;
	float t = TIME * speed;
	// The interlaced sway: each backdrop line shifts sideways, odd lines against even ones.
	float line = mod(floor(fc.y / pixel), 2.0) * 2.0 - 1.0;
	uv.x += 0.03 * sin(uv.y * 16.0 + t * 1.6) + line * 0.012 * sin(t * 2.3 + uv.y * 22.0);
	uv.y += 0.018 * sin(uv.x * 10.0 - t * 1.2);
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	// The vortex: spiral arms winding inwards, roughened by noise.
	float swirl = a * 3.0 + log(r + 0.04) * 5.5 - t * 0.7;
	float warp = fbm(vec2(swirl * 0.55, r * 3.5 - t * 0.25));
	float bands = sin(swirl + warp * 4.5 + 2.5 * sin(r * 8.0 - t * 0.9));
	float pulse = 0.5 + 0.5 * sin(t * 0.8 - r * 4.5);
	float v = smoothstep(-0.25, 0.95, bands) * (0.5 + 0.5 * pulse);
	vec3 dark = vec3(0.04, 0.0, 0.02);
	vec3 red = vec3(0.52, 0.02, 0.06);
	vec3 hot = vec3(0.98, 0.38, 0.32);
	vec3 col = mix(dark, red, v);
	col = mix(col, hot, clamp((v - 0.72) * 3.5, 0.0, 1.0) * 0.55);
	// The dark heart at the centre.
	col *= 0.35 + 0.65 * smoothstep(0.0, 0.3, r);
	col = floor(col * 7.0 + 0.5) / 7.0;
	float alpha = keep_alpha ? COLOR.a : 1.0;
	COLOR = vec4(col, alpha * strength);
}
