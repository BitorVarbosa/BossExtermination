// Ereshkigal's floor (roadmap milestone 24; DECISIONS TB4; UI_DESIGN 36.2): a cosmic backdrop, as the user asked
// ("a cosmic/galactic/space feeling"): deep space with slow violet and teal nebulae drifting through it and three layers
// of twinkling stars moving at their own pace. Screen-space (SCREEN_UV), so the layer behind the map, the fog's
// unexplored cells and the faint veil over the floor show one continuous sky; quantised to blocks of [pixel] screen
// pixels and to a few colour steps, so it sits with the pixel art. Presentation only (BossBackdrop).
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
	p = fract(p * vec2(234.34, 435.21));
	p += dot(p, p + 34.23);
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
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.02 + vec2(11.7, 3.9);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 fc = floor(FRAGCOORD.xy / pixel) * pixel;
	vec2 uv = (fc - 0.5 * res) / res.y;
	float t = TIME * speed;
	vec2 drift = uv + vec2(t * 0.008, t * 0.003);
	float n1 = fbm(drift * 2.0 + vec2(0.0, t * 0.015));
	float n2 = fbm(drift * 3.4 - vec2(t * 0.012, 0.0) + n1 * 1.5);
	vec3 space = vec3(0.012, 0.01, 0.04);
	vec3 violet = vec3(0.34, 0.1, 0.48);
	vec3 teal = vec3(0.04, 0.32, 0.42);
	vec3 col = space;
	col += violet * smoothstep(0.42, 0.92, n1) * 0.85;
	col += teal * smoothstep(0.5, 1.0, n2) * 0.7;
	// A faint band of dust across the sky.
	col += vec3(0.18, 0.12, 0.3) * smoothstep(0.22, 0.0, abs(uv.y + 0.35 * uv.x - 0.05 + 0.08 * (n1 - 0.5))) * 0.35;
	// The stars: three hashed grids, each its own size, drift and twinkle.
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float scale = 26.0 + fi * 22.0;
		vec2 q = (uv + vec2(t * 0.004 * (fi + 1.0), t * 0.001 * fi)) * scale;
		vec2 cell = floor(q);
		float h = hash(cell + fi * 31.0);
		if (h > 0.972) {
			float twinkle = 0.55 + 0.45 * sin(t * (0.8 + h * 3.0) + h * 50.0);
			vec2 f = fract(q) - 0.5;
			float d = length(f);
			vec3 tint = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.9, 0.75), hash(cell + 7.0));
			col += tint * twinkle * smoothstep(0.3 - fi * 0.05, 0.0, d);
		}
	}
	col = floor(col * 9.0 + 0.5) / 9.0;
	float alpha = keep_alpha ? COLOR.a : 1.0;
	COLOR = vec4(col, alpha * strength);
}
